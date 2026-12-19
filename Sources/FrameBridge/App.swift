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
    var anchor: StatusAnchor?
    var anchored: Bool { anchor != nil }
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
    private let presentation = PanelPresentation()
    private var item: NSStatusItem?
    private var lastStandaloneTopLeft: NSPoint? = UserDefaults.standard.string(forKey: "controlTopLeft").map(NSPointFromString)
    private struct Transition {
        let link: CADisplayLink
        let start: CFTimeInterval
        let motion: StatusPanelMotion
        var pose: StatusPanelMotion.Pose
        var target: NSRect
    }
    private var transition: Transition?
    private var dismissing = false
    private var outsideClick: Any?
    private var shutdown = Shutdown()
    private var activity: NSObjectProtocol?
    private var outputReopenDeadline: TimeInterval = 0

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
            finishTransition()
            if window.anchored { detach() }
        }
        window.dismiss = { [weak self] in self?.hide() }
        presentation.update(for: window.screen ?? .main, anchor: nil)
        let root = Panel(controller: controller, presentation: presentation,
                         close: { [weak self] in self?.hide() },
                         quit: { [weak self] in self?.requestQuit() })
            .onGeometryChange(for: CGSize.self) { $0.size } action: { [weak self] size in
                self?.resize(size)
            }
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        window.contentView = PanelViewport(host: hosting, size: window.frame.size)
        controller.takeFocus = { [weak self] in
            guard let self, self.window.isVisible else { return }
            self.window.makeKeyAndOrderFront(nil)
        }
        controller.requestForeground = { [weak self] in self?.activateForOutput() }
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
        var rect = transition?.target ?? window.frame
        guard abs(rect.height - height) > 0.25 else { return }
        rect.origin.y = rect.maxY - height
        rect.size.height = height
        if let screen = window.screen { rect = constrained(rect, to: screen.visibleFrame) }
        (window.contentView as? PanelViewport)?.setLayoutSize(rect.size)
        if let animation = transition {
            transition?.target = rect
            draw(animation.pose, target: rect)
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
        controller.panelRequested()
        if window.anchored { hide(explicitly: false) }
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
        stopWatchingOutsideClicks()
        window.anchor = nil
        window.level = .normal
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .canJoinAllApplications]
    }

    func windowDidMove(_ notification: Notification) {
        rememberPosition()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        presentation.update(for: window.screen, anchor: window.anchor)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        presentation.update(for: window.screen, anchor: window.anchor)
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

    private func hide(explicitly: Bool = true) {
        guard !dismissing else { return }
        stopWatchingOutsideClicks()
        dismissing = true
        defer { dismissing = false }
        rememberPosition()
        let wasVisible = window.isVisible
        window.orderOut(nil)
        finishTransition()
        if wasVisible { presentation.didHide(explicitly: explicitly) }
    }

    private func finishTransition() {
        guard let animation = transition else { return }
        transition = nil
        animation.link.invalidate()
        window.setFrame(animation.target, display: window.isVisible)
        window.invalidateShadow()
        window.alphaValue = 1
        window.ignoresMouseEvents = false
    }

    private func animate(closing: Bool, to frame: NSRect, screen: NSScreen) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            if closing { hide(); return }
            finishTransition()
            window.setFrame(frame, display: true)
            window.invalidateShadow()
            return
        }
        let initial = transition?.pose ?? (closing ? .open : .init(contraction: 1, opacity: 0.10))
        transition?.link.invalidate()
        let link = screen.displayLink(target: self, selector: #selector(stepTransition(_:)))
        let motion = StatusPanelMotion(closing: closing, initial: initial)
        transition = Transition(link: link, start: CACurrentMediaTime(), motion: motion, pose: initial, target: frame)
        window.ignoresMouseEvents = closing
        draw(initial, target: frame)
        link.add(to: .main, forMode: .common)
    }

    private func presentAnchored(at frame: NSRect, screen: NSScreen) {
        animate(closing: false, to: frame, screen: screen)
        // Ordering a passive status panel must not switch back to the
        // application or Stage Manager group that last owned the display.
        window.orderFrontRegardless()
        if NSApp.isActive { window.makeKey() }
        stopWatchingOutsideClicks()
        // macOS may deliver a global mouse-down for our own status item
        // before AppKit sends its action. Only the action may toggle it.
        outsideClick = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] event in
            guard let self, self.window.anchored, self.window.isVisible else { return }
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
            guard event.type == .otherMouseDown || !self.overStatusItem(point) else { return }
            self.hide(explicitly: false)
        }
    }

    private func stopWatchingOutsideClicks() {
        if let outsideClick { NSEvent.removeMonitor(outsideClick) }
        outsideClick = nil
    }

    @objc private func stepTransition(_ link: CADisplayLink) {
        guard let animation = transition, animation.link === link else { return }
        guard window.isVisible, window.anchored else { finishTransition(); return }
        let t = link.targetTimestamp - animation.start
        guard t < animation.motion.duration, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            if animation.motion.closing { hide() } else { finishTransition() }
            return
        }
        let pose = animation.motion.pose(at: t)
        transition?.pose = pose
        draw(pose, target: animation.target)
    }

    private func draw(_ pose: StatusPanelMotion.Pose, target: NSRect) {
        guard let anchor = window.anchor else { return }
        let rect = pose.frame(target, anchoredAt: anchor.x)
        window.alphaValue = pose.opacity
        if rect != window.frame {
            window.setFrame(rect, display: true)
            window.invalidateShadow()
        }
    }

    @objc private func statusClick(_ button: NSStatusBarButton) {
        guard shutdown.isRunning else { return }
        controller.panelRequested()
        if let event = NSApp.currentEvent, StatusMenu.shouldOpen(event.type, event.modifierFlags) {
            if window.anchored && window.isVisible { hide(explicitly: false) }
            let automatic = controller.mode == .auto
            let lowLatency = controller.lowLatency
            let menu = StatusMenu.make(selection: controller.selectedSource, automatic: automatic,
                                       lowLatency: lowLatency, transitioning: controller.switching,
                                       mirrors: controller.mirrorChoices(), waitingMirror: controller.waitingMirror,
                                       waitingForExtension: controller.waitingForExtension) { [weak self] action in
                guard let self, self.shutdown.isRunning else { return }
                switch action {
                case .open: self.showControlWindow()
                case .extend: self.controller.select(.desktop)
                case .resolve: self.controller.select(.resolve)
                case .automatic: self.controller.setAutomatic(!automatic)
                case .lowLatency: self.controller.setLowLatency(!lowLatency)
                case .cancelWaiting: self.controller.cancelWaitingOutput()
                case .quit: self.requestQuit()
                }
            }
            StatusMenu.present(menu, from: button)
            return
        }
        toggle()
    }

    private func statusAnchor(at point: NSPoint, screen: NSScreen, allowProxy: Bool) -> StatusAnchor? {
        guard let button = item?.button, let owner = button.window else { return nil }
        let icon = owner.convertToScreen(button.convert(button.bounds, to: nil))
        // Only an action from the button proves a click on its remote copy.
        guard allowProxy || screen.frame.intersects(icon) else { return nil }
        return StatusAnchor(icon: icon, pointer: point, screen: screen.frame, visible: screen.visibleFrame,
                            barHeight: max(screen.safeAreaInsets.top, NSStatusBar.system.thickness))
    }

    private func overStatusItem(_ point: NSPoint) -> Bool {
        // Prefer the live position when another status item has moved ours.
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }),
           let current = statusAnchor(at: point, screen: screen, allowProxy: false) {
            return current.contains(point)
        }
        return window.anchor?.contains(point) == true
    }

    private func toggle() {
        if window.isVisible, window.anchored {
            guard let screen = window.screen else { hide(); return }
            animate(closing: transition?.motion.closing != true,
                    to: transition?.target ?? window.frame, screen: screen)
            return
        }
        if window.isVisible { hide(explicitly: false) }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? item?.button?.window?.screen ?? .main,
              let anchor = statusAnchor(at: mouse, screen: screen, allowProxy: true) else {
            showControlWindow()
            return
        }
        var rect = window.frame
        rect.origin.x = anchor.x - rect.width / 2
        rect.origin.y = anchor.top - rect.height
        window.anchor = anchor
        presentation.update(for: screen, anchor: anchor)
        window.level = .popUpMenu
        window.collectionBehavior = [.transient, .canJoinAllSpaces, .fullScreenAuxiliary,
                                     .canJoinAllApplications, .ignoresCycle]
        presentAnchored(at: constrained(rect, to: screen.visibleFrame), screen: screen)
    }

    func windowDidResignKey(_ notification: Notification) {
        guard window.anchored, window.isVisible, !overStatusItem(NSEvent.mouseLocation) else { return }
        hide(explicitly: false)
    }

    private func activateForOutput() {
        guard shutdown.isRunning, let url = NSRunningApplication.current.bundleURL,
              url.pathExtension == "app" else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.createsNewApplicationInstance = false
        config.promptsUserIfNeeded = false
        config.addsToRecentItems = false
        outputReopenDeadline = ProcessInfo.processInfo.systemUptime + 0.75
        NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if ProcessInfo.processInfo.systemUptime < outputReopenDeadline {
            // Do not detach an anchored panel or show a new one for a status-menu action.
            outputReopenDeadline = 0
            return false
        }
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
