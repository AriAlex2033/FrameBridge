import AppKit
import QuartzCore
import VirtualDesktop

/// Two actual desktop windows. The second must go through ScreenCaptureKit,
/// color conversion and normal DeckLink scheduling, exactly like other content.
@MainActor
final class LatencyClock: NSObject {
    private var panels: [ClockPanel] = []
    private var link: CADisplayLink?
    private var started: CFTimeInterval = 0
    private var onClose: (() -> Void)?

    func start(displayID: CGDirectDisplayID, onClose: @escaping () -> Void) throws {
        stop()
        let primary = CGMainDisplayID()
        let screens = NSScreen.screens
        guard FBDesktopIsExtended(displayID), !FBDesktopIsOwned(primary),
              let mac = screens.first(where: { $0.clockID == primary }),
              let monitor = screens.first(where: { $0.clockID == displayID }) else {
            throw ClockError("请先切换到独立的映桥扩展屏，再开始延迟测试。")
        }

        let digits = try ClockPanel.renderDigits()
        let main = ClockPanel(screen: mac, primary: true, digits: digits)
        let output = ClockPanel(screen: monitor, primary: false, digits: digits)
        panels = [main, output]
        self.onClose = onClose
        for panel in panels {
            panel.dismiss = { [weak self] in self?.finish() }
        }
        // A weak callback keeps the display link from retaining its owner.
        main.tick = { [weak self] in self?.update() }
        let refresh = mac.displayLink(target: main, selector: #selector(ClockPanel.step(_:)))
        link = refresh
        started = CACurrentMediaTime()
        update()
        output.orderFrontRegardless()
        main.orderFrontRegardless()
        guard panels.allSatisfy({ $0.screen?.clockID == $0.displayID }) else {
            stop()
            throw ClockError("无法将计时画面分别放到主屏和映桥扩展屏，请检查显示器排列。")
        }
        // Leave another app's keyboard focus alone if our controls aren't key.
        if NSApp.isActive || NSApp.keyWindow != nil { main.makeKey() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        refresh.add(to: .main, forMode: .common)
    }

    private func update() {
        // One sample, one transaction. Never accumulate frame intervals or
        // wrap at a second/minute boundary: a photo only needs subtraction.
        let ms = UInt64(max(0, CACurrentMediaTime() - started) * 1_000)
        let value = String(format: "%06llu", ms)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for panel in panels { panel.show(value) }
        CATransaction.commit()
    }

    @objc private func screensChanged() {
        guard let main = panels.first, let output = panels.last else { return }
        if main.displayID != CGMainDisplayID() || !FBDesktopIsExtended(output.displayID)
            || panels.contains(where: { $0.screen?.clockID != $0.displayID }) {
            finish()
        }
    }

    private func finish() {
        let notify = onClose
        stop()
        notify?()
    }

    func stop() {
        onClose = nil
        NotificationCenter.default.removeObserver(self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        link?.invalidate()
        link = nil
        for panel in panels {
            panel.dismiss = nil
            panel.tick = nil
            panel.close()
        }
        panels.removeAll()
    }

    isolated deinit { stop() }
}

private struct ClockError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}

private extension NSScreen {
    var clockID: CGDirectDisplayID? {
        deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID
    }
}

@MainActor
private final class ClockPanel: NSPanel {
    let displayID: CGDirectDisplayID
    var dismiss: (() -> Void)?
    var tick: (() -> Void)?
    private let primary: Bool
    private let heading = NSTextField(labelWithString: "")
    private let hint = NSTextField(labelWithString: "")
    private let button = NSButton(title: "", target: nil, action: nil)
    private let digits: [CGImage]
    private var places: [CALayer] = []
    private var last: [UInt8] = []
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(screen: NSScreen, primary: Bool, digits: [CGImage]) {
        displayID = screen.clockID ?? 0
        self.primary = primary
        self.digits = digits
        let safe = screen.visibleFrame
        let w = min(1350, safe.width * 0.84, safe.height * 2.0).rounded(.down)
        let h = (w * 0.4).rounded(.down)
        let frame = NSRect(x: (safe.midX - w / 2).rounded(), y: (safe.midY - h / 2).rounded(),
                           width: w, height: h)
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        isMovable = false
        hidesOnDeactivate = false
        animationBehavior = .none
        level = .floating
        collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        appearance = NSAppearance(named: .darkAqua)
        let face = NSView(frame: NSRect(origin: .zero, size: frame.size))
        face.wantsLayer = true
        face.layer?.backgroundColor = NSColor(srgbRed: 0.055, green: 0.069, blue: 0.091, alpha: 1).cgColor
        face.layer?.cornerRadius = min(35, w * 0.035)
        face.layer?.cornerCurve = .continuous
        contentView = face

        heading.font = .systemFont(ofSize: w * 0.027, weight: .semibold)
        heading.textColor = primary ? .systemCyan : .systemMint
        face.addSubview(heading)
        hint.font = .systemFont(ofSize: w * 0.022, weight: .medium)
        hint.textColor = NSColor(white: 0.83, alpha: 1)
        face.addSubview(hint)
        button.target = self
        button.action = #selector(finish)
        button.bezelStyle = .glass
        button.borderShape = .capsule
        button.controlSize = .large
        button.keyEquivalent = "\u{1B}"
        face.addSubview(button)

        updateLanguage()
        NotificationCenter.default.addObserver(self, selector: #selector(updateLanguage(_:)),
                                               name: .uiLanguageChanged, object: nil)
    }

    @objc private func updateLanguage(_ notification: Notification? = nil) {
        guard let face = contentView else { return }
        let w = face.bounds.width, h = face.bounds.height
        title = L10n.text(primary ? "主屏" : "监视器")
        heading.stringValue = L10n.text("%@  ·  毫秒 (ms)", title)
        heading.sizeToFit()
        heading.setFrameOrigin(NSPoint(x: w * 0.05, y: h * 0.865 - heading.frame.height / 2))
        hint.stringValue = L10n.text("同框拍照    主屏读数 − 监视器读数 ≈ 延迟 (ms)")
        hint.sizeToFit()
        hint.setFrameOrigin(NSPoint(x: (w - hint.frame.width) / 2, y: h * 0.133 - hint.frame.height / 2))
        button.title = L10n.text("结束测试")
        button.toolTip = L10n.text("结束两块屏幕上的测试（Esc）")
        button.sizeToFit()
        button.setFrameOrigin(NSPoint(x: w * 0.95 - button.frame.width, y: h * 0.865 - button.frame.height / 2))
    }

    @objc func step(_ link: CADisplayLink) { tick?() }
    @objc private func finish() { dismiss?() }
    override func cancelOperation(_ sender: Any?) { dismiss?() }
    override func performClose(_ sender: Any?) { dismiss?() }

    // Rasterize just ten glyphs once. Both windows reference the same images;
    // a tick only exchanges the changed digits and never relayouts the text.
    static func renderDigits() throws -> [CGImage] {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 432, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        return try (0...9).map { number in
            guard let ctx = CGContext(data: nil, width: 320, height: 400, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw ClockError("无法生成计时画面。")
            }
            let text = NSAttributedString(string: String(number), attributes: attributes)
            let line = CTLineCreateWithAttributedString(text)
            let box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            ctx.textPosition = CGPoint(x: 160 - box.midX, y: 200 - box.midY)
            CTLineDraw(line, ctx)
            guard let image = ctx.makeImage() else { throw ClockError("无法生成计时画面。") }
            return image
        }
    }

    func show(_ value: String) {
        guard let face = contentView, let layer = face.layer else { return }
        let count = value.utf8.count
        if places.count != count {
            for place in places { place.removeFromSuperlayer() }
            let width = (face.bounds.width * 0.91 / CGFloat(count)).rounded(.down)
            let start = (face.bounds.width - width * CGFloat(count)) / 2
            places = (0..<count).map { index in
                let place = CALayer()
                place.frame = CGRect(x: start + width * CGFloat(index), y: face.bounds.midY - width * 0.625,
                                     width: width, height: width * 1.25)
                layer.addSublayer(place)
                return place
            }
            last = Array(repeating: 255, count: count)
        }
        for (i, byte) in value.utf8.enumerated() where byte != last[i] {
            places[i].contents = digits[Int(byte - 48)]
            last[i] = byte
        }
    }
}
