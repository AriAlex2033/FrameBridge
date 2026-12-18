import AppKit
import QuartzCore
import SwiftUI
import Hardware

@main @MainActor struct FrameBridge {
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}

// Keep SwiftUI's layout at its final size. AppKit maps that coordinate space
// into the moving window, so the glass controls and their hit regions scale
// together. The actual window edge (and its system shadow) follows the bounce.
@MainActor private final class PanelViewport: NSView {
    private let canvas = NSView()
    private let host: NSView

    init(host: NSView, size: NSSize) {
        self.host = host
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        canvas.autoresizesSubviews = false
        addSubview(canvas)
        canvas.addSubview(host)
        setLayoutSize(size)
    }

    required init?(coder: NSCoder) { fatalError() }

    func setLayoutSize(_ size: NSSize) {
        host.frame = NSRect(origin: .zero, size: size)
        fitCanvas()
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) { fitCanvas() }

    private func fitCanvas() {
        canvas.frame = bounds
        canvas.bounds = host.frame
    }
}

// A single alpha mask supplies the rounded shape and system shadow. The menu-bar
// surface must not activate our application just to become legible, since that
// can change whether Resolve retains the hardware.
@MainActor final class ControlWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { !anchored }
    var anchored = false
    var dismiss: (() -> Void)?
    var prepareDrag: (() -> Void)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Panel.width, height: 174),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = L10n.text("映桥")
        isOpaque = false
        backgroundColor = .clear
        isReleasedWhenClosed = false
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = true
        isMovableByWindowBackground = false
        animationBehavior = .none
        setAccessibilityRole(.window)
        setAccessibilitySubrole(.standardWindow)
    }

    override func sendEvent(_ event: NSEvent) {
        // NSHostingView consumes mouseDown even over the title's plain text.
        // Start the system drag from the icon and title before SwiftUI hit testing.
        // Leave all of the trailing controls and every row below the header alone.
        if event.type == .leftMouseDown, let contentView {
            let p = event.locationInWindow
            let title = NSRect(x: 0, y: contentView.frame.maxY - 48,
                               width: max(0, contentView.frame.width - 96), height: 48)
            if title.contains(p) {
                prepareDrag?()
                performDrag(with: event)
                return
            }
        }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) { dismiss?() }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private lazy var controller = Controller()
    private lazy var window = ControlWindow()
    private var item: NSStatusItem?
    private var lastStandaloneTopLeft: NSPoint? = UserDefaults.standard.string(forKey: "controlTopLeft").map(NSPointFromString)
    private struct Entrance {
        let link: CADisplayLink
        let start: CFTimeInterval
        let iconX: CGFloat
        var target: NSRect
    }
    private var entrance: Entrance?
    private var dismissing = false
    private var shutdown = Shutdown()
    private var activity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.item = item
        item.button?.target = self
        item.button?.action = #selector(statusClick(_:))
        item.button?.sendAction(on: StatusMenu.events)
        NotificationCenter.default.addObserver(self, selector: #selector(updateLanguage(_:)),
                                                name: .uiLanguageChanged, object: nil)
        item.button?.setAccessibilityLabel(L10n.text("映桥"))
        window.delegate = self
        window.prepareDrag = { [weak self] in
            guard let self else { return }
            finishEntrance()
            if window.anchored { detach() }
        }
        window.dismiss = { [weak self] in self?.hide() }
        let root = Panel(controller: controller, close: { [weak self] in self?.hide() },
                         quit: { [weak self] in self?.requestQuit() })
            .onGeometryChange(for: CGSize.self) { $0.size } action: { [weak self] size in
                self?.resize(size)
            }
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        window.contentView = PanelViewport(host: hosting, size: window.frame.size)
        controller.takeFocus = { [weak self] in self?.window.makeKeyAndOrderFront(nil) }
        controller.closePanel = { [weak self] in self?.hide() }
        controller.onTransition = { [weak self] phase in self?.indicate(phase) }
        indicate(controller.phase)
        if NSWorkspace.shared.frontmostApplication?.bundleIdentifier != "com.blackmagic-design.DaVinciResolve" {
            showControlWindow()
        }
    }

    private func resize(_ size: CGSize) {
        guard size.height > 90 else { return }
        let height = ceil(size.height)
        var rect = entrance?.target ?? window.frame
        guard abs(rect.height - height) > 0.25 else { return }
        rect.origin.y = rect.maxY - height
        rect.size.height = height
        if let screen = window.screen { rect = constrained(rect, to: screen.visibleFrame) }
        (window.contentView as? PanelViewport)?.setLayoutSize(rect.size)
        if let animation = entrance {
            entrance?.target = rect
            drawEntrance(at: CACurrentMediaTime() - animation.start)
        } else {
            window.setFrame(rect, display: true)
            window.invalidateShadow()
        }
    }

    private func constrained(_ rect: NSRect, to bounds: NSRect) -> NSRect {
        let safe = bounds.insetBy(dx: 7, dy: 6)
        var frame = rect
        // A half-point icon center must not enlarge the resting panel by a
        // point and leave text scaled after the spring has settled.
        frame.origin.x = min(max(frame.minX, safe.minX), safe.maxX - rect.width).rounded()
        frame.origin.y = min(max(frame.minY, safe.minY), safe.maxY - rect.height).rounded()
        return frame
    }

    private func showControlWindow() {
        guard shutdown.isRunning else { return }
        if window.anchored { hide() }
        if window.isVisible {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            return
        }
        detach()
        if let top = lastStandaloneTopLeft,
           let screen = NSScreen.screens.first(where: { $0.frame.contains(top) }) {
            let frame = NSRect(origin: NSPoint(x: top.x, y: top.y - window.frame.height), size: window.frame.size)
            window.setFrame(constrained(frame, to: screen.visibleFrame), display: true)
        } else {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func detach() {
        window.anchored = false
        window.level = .normal
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    }

    func windowDidMove(_ notification: Notification) {
        rememberPosition()
    }

    private func rememberPosition() {
        guard !window.anchored, window.isVisible else { return }
        let top = NSPoint(x: window.frame.minX, y: window.frame.maxY)
        guard top != lastStandaloneTopLeft else { return }
        lastStandaloneTopLeft = top
        UserDefaults.standard.set(NSStringFromPoint(top), forKey: "controlTopLeft")
    }

    @objc private func updateLanguage(_ notification: Notification) {
        let title = L10n.text("映桥")
        window.title = title
        item?.button?.setAccessibilityLabel(title)
        item?.button?.toolTip = title + " · " + controller.statusSummary
    }

    private func indicate(_ phase: Phase) {
        let live = phase == .running
        let resource = live ? "MonitorLiveTemplate" : "MonitorTemplate"
        let symbol = live ? "rectangle.on.rectangle.angled.fill" : "rectangle.on.rectangle.angled"
        let icon = Bundle.main.url(forResource: resource, withExtension: "pdf")
            .flatMap { NSImage(contentsOf: $0) }
            ?? NSImage(systemSymbolName: symbol, accessibilityDescription: L10n.text("映桥"))
        icon?.size = NSSize(width: 23, height: 16)
        icon?.isTemplate = true
        item?.button?.image = icon
        item?.button?.toolTip = L10n.text("映桥") + " · " + controller.statusSummary
        if live && activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                reason: L10n.text("向 UltraStudio 输出实时画面"))
        } else if !live, let token = activity {
            ProcessInfo.processInfo.endActivity(token)
            activity = nil
        }
    }

    private func hide() {
        guard !dismissing else { return }
        dismissing = true
        defer { dismissing = false }
        rememberPosition()
        if window.isVisible { UserDefaults.standard.set(true, forKey: Panel.tipKey) }
        window.orderOut(nil)
        finishEntrance()
    }

    private func finishEntrance() {
        guard let animation = entrance else { return }
        entrance = nil
        animation.link.invalidate()
        window.setFrame(animation.target, display: window.isVisible)
        window.invalidateShadow()
        window.alphaValue = 1
    }

    private func presentAnchored(at frame: NSRect, iconX: CGFloat, screen: NSScreen) {
        finishEntrance()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            window.setFrame(frame, display: true)
            window.invalidateShadow()
        } else {
            let link = screen.displayLink(target: self, selector: #selector(stepEntrance(_:)))
            entrance = Entrance(link: link, start: CACurrentMediaTime(), iconX: iconX, target: frame)
            drawEntrance(at: 0)
            link.add(to: .main, forMode: .common)
        }
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func stepEntrance(_ link: CADisplayLink) {
        guard let animation = entrance, animation.link === link else { return }
        guard window.isVisible, window.anchored else { finishEntrance(); return }
        drawEntrance(at: max(0, link.targetTimestamp - animation.start))
    }

    private func drawEntrance(at t: CFTimeInterval) {
        guard let animation = entrance else { return }
        // Settle at the first return to 100%; a second, subpixel oscillation
        // would look like a one-point flicker when rounded to window frames.
        guard t < 0.29, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            finishEntrance()
            return
        }
        // Underdamped step response, from 74% to a single 102.2% peak at
        // 170 ms. Move the top edge down through the six-point menu gap.
        let phase = 18.5 * t
        let spring = exp(-14.6 * t) * (cos(phase) + (14.6 / 18.5) * sin(phase))
        let scale = 1 - 0.26 * spring
        let frame = animation.target
        // Keep the point just below the icon fixed in X even at a screen edge
        // where the panel has been shifted away from the center of the icon.
        let size = NSSize(width: (frame.width * scale).rounded(), height: (frame.height * scale).rounded())
        let left = animation.iconX + (frame.minX - animation.iconX) * (size.width / frame.width)
        let top = frame.maxY + 6 * max(0, spring)
        let rect = NSRect(x: left.rounded(), y: top.rounded() - size.height, width: size.width, height: size.height)
        let fade = max(0, 1 - t / 0.14)
        window.alphaValue = 1 - 0.9 * fade * fade
        if rect != window.frame {
            window.setFrame(rect, display: true)
            window.invalidateShadow()
        }
    }

    @objc private func statusClick(_ button: NSStatusBarButton) {
        guard shutdown.isRunning else { return }
        if let event = NSApp.currentEvent, StatusMenu.shouldOpen(event.type, event.modifierFlags) {
            if window.anchored && window.isVisible { hide() }
            let automatic = controller.mode == .auto
            let lowLatency = controller.lowLatency
            let menu = StatusMenu.make(selection: controller.selectedSource, automatic: automatic,
                                       lowLatency: lowLatency, transitioning: controller.switching,
                                       mirrors: controller.mirrorChoices(), waitingMirror: controller.waitingMirror) { [weak self] action in
                guard let self, self.shutdown.isRunning else { return }
                switch action {
                case .open: self.showControlWindow()
                case .extend: self.controller.select(.desktop)
                case .resolve: self.controller.select(.resolve)
                case .automatic: self.controller.setAutomatic(!automatic)
                case .lowLatency: self.controller.setLowLatency(!lowLatency)
                case .cancelMirror: self.controller.cancelWaitingMirror()
                case .quit: self.requestQuit()
                }
            }
            StatusMenu.present(menu, from: button)
            return
        }
        toggle()
    }

    private func toggle() {
        if window.isVisible && window.anchored { hide(); return }
        if window.isVisible { hide() }
        guard let button = item?.button, let owner = button.window else {
            showControlWindow()
            return
        }
        let target = owner.convertToScreen(button.convert(button.bounds, to: nil))
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? owner.screen ?? .main
        guard let screen else { showControlWindow(); return }
        let x = screen.frame.intersects(target) ? target.midX : mouse.x
        var rect = window.frame
        rect.origin.x = x - rect.width / 2
        rect.origin.y = screen.visibleFrame.maxY - rect.height - 6
        window.anchored = true
        window.level = .popUpMenu
        window.collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
        presentAnchored(at: constrained(rect, to: screen.visibleFrame), iconX: x, screen: screen)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard window.anchored, window.isVisible else { return }
        // Let a second click on the same status item reach toggle() before dismissal.
        if let button = item?.button, let owner = button.window,
           owner.convertToScreen(button.convert(button.bounds, to: nil)).contains(NSEvent.mouseLocation) {
            return
        }
        hide()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showControlWindow()
        return true
    }

    private func requestQuit() {
        if shutdown.request(fromSystem: false) == .begin { beginShutdown() }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        switch shutdown.request(fromSystem: true) {
        case .ready: return .terminateNow
        case .begin: beginShutdown()
        case .waiting: break
        }
        return .terminateLater
    }

    private func beginShutdown() {
        // A menu action must return before AppKit starts its modal quit loop.
        // Finish asynchronously first. A system quit already in progress gets
        // one reply instead of a second, nested call to terminate(_:).
        Task { @MainActor in
            hide()
            await controller.finish()
            switch shutdown.finished() {
            case .reply: NSApp.reply(toApplicationShouldTerminate: true)
            case .terminate: NSApp.terminate(nil)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let item { NSStatusBar.system.removeStatusItem(item) }
        _ = fbStop()
    }
}
