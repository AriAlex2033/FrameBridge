import AppKit
import CoreVideo
import VirtualDesktop

private let ramp = [0, 8, 16, 32, 64, 128, 192, 255]
private final class Patches: NSView {
    override func draw(_ rect: NSRect) {
        for (index, code) in ramp.enumerated() {
            let v = CGFloat(code) / 255
            NSColor(srgbRed: v, green: v, blue: v, alpha: 1).setFill()
            NSRect(x: index * 240, y: 0, width: 240, height: 1080).fill()
        }
    }
}

private final class Reader: @unchecked Sendable {
    private let lock = NSLock()
    private var latest = ([Int](), false, Data())
    func read(_ image: CVPixelBuffer, _ wide: Bool) {
        guard CVPixelBufferLockBaseAddress(image, .readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        guard let ptr = CVPixelBufferGetBaseAddress(image)?.assumingMemoryBound(to: UInt8.self) else { return }
        let row = CVPixelBufferGetBytesPerRow(image) * 500
        let samples = ramp.indices.map { Int(ptr[row + 480 + $0 * 960]) }
        let space = CVBufferCopyAttachment(image, kCVImageBufferCGColorSpaceKey, nil)
        let data = space.map { ($0 as! CGColorSpace).copyICCData() as Data? } ?? nil
        lock.withLock { latest = (samples, wide, data ?? Data()) }
    }
    func result() -> ([Int], Bool, Data) { lock.withLock { latest } }
}

@main @MainActor struct CheckLiveColor {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await run() }
        app.run()
    }

    static func run() async {
        guard DesktopSource.authorized else { print("Missing screen capture permission"); exit(2) }
        guard !NSScreen.screens.contains(where: { FBDesktopIsExtended($0.cgID) }) else { print("Already in use"); exit(3) }
        let mainID = CGMainDisplayID()
        let mainData = CGDisplayCopyColorSpace(mainID).copyICCData() as Data?
        let suite = "FrameBridge.Test." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        let color = DisplayColor(defaults: prefs)
        let source = DesktopSource(color: color), reader = Reader()
        var window: NSWindow?
        var ok = false
        do {
            try await source.start(fps: 24, onFrame: { image, wide, _ in reader.read(image, wide) }, onError: { print("error", $0) })
            guard let s = color.display, let scr = NSScreen.screens.first(where: { $0.cgID == s.displayID }) else {
                throw ColorFailure("Cannot find the test display")
            }
            let w = NSWindow(contentRect: scr.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window = w
            w.setFrame(scr.frame, display: true)
            w.colorSpace = .sRGB
            w.contentView = Patches(frame: NSRect(origin: .zero, size: scr.frame.size))
            w.orderFrontRegardless()
            let profile = URL(fileURLWithPath: "/System/Library/ColorSync/Profiles/")
            let steps: [(ColorChoice, Bool)] = [
                (.reference, false), (.installed(profile.appendingPathComponent("Display P3.icc")), true),
                (.custom(ProfileSpec(.rec709, gamma: .rec709)), false),
                (.installed(profile.appendingPathComponent("ITU-2020.icc")), true),
                (.custom(ProfileSpec(.bt2020)), false),
                (.factory, true), (.reference, false)
            ]
            var passed = 0
            for (choice, external) in steps {
                let file = try choice.file()
                guard let target = file ?? s.factoryProfileURL else { throw ColorFailure("Missing factory profile") }
                if external {
                    guard s.assignProfile(file) else { throw ColorFailure("ColorSync write failed") }
                } else { color.select(choice) }
                let data = try Data(contentsOf: target)
                let dst = CGColorSpace(iccData: data as CFData)!
                guard FBProfileName(target) != nil else { throw ColorFailure("Missing profile description") }
                let expected: [Int] = ramp.map { code in
                    let v = CGFloat(code) / 255
                    // Evaluate our own SDR profiles analytically. The default
                    // CGColor conversion can interpolate across dark gray values.
                    if case .custom(let spec) = choice {
                        let x = Double(v)
                        let light = x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
                        if spec.gamma == .g24 { return Int((255 * pow(light, 1 / 2.4)).rounded()) }
                        if spec.gamma == .rec709 {
                            let encoded = light < 0.018 ? 4.5 * light : 1.099 * pow(light, 0.45) - 0.099
                            return Int((encoded * 255).rounded())
                        }
                    }
                    let rgb = CGColor(srgbRed: v, green: v, blue: v, alpha: 1)
                    let val = rgb.converted(to: dst, intent: .relativeColorimetric, options: nil)!.components![0]
                    return Int((val * 255).rounded())
                }
                var good = false
                for _ in 0..<35 {
                    try await Task.sleep(for: .milliseconds(85))
                    let (values, wide, icc) = reader.result()
                    if color.choice == choice && !color.applying && icc == data && wide == choice.uses2020 &&
                       values.count == expected.count && zip(values, expected).allSatisfy({ abs($0 - $1) <= 1 }) &&
                       s.profileURL?.path == target.path && FBProfileIsActive(s.displayID, target) {
                        good = true
                        break
                    }
                }
                let (actual, wide, icc) = reader.result()
                print(good ? "PASS" : "FAIL", external ? "ColorSync → app" : "app → ColorSync", choice.title,
                      color.activeName ?? "nil", "actual", actual, "expected", expected, "2020", wide, "ICC", icc == data)
                fflush(stdout)
                if good { passed += 1 }
            }
            ok = passed == steps.count && DisplayColor(defaults: prefs).choice == .reference
            w.orderOut(nil)
        } catch { print("Error", error.localizedDescription) }
        window?.orderOut(nil)
        await source.stop()
        prefs.removePersistentDomain(forName: suite)
        let stable = mainID == CGMainDisplayID() && mainData == CGDisplayCopyColorSpace(mainID).copyICCData() as Data?
        print("unchanged main display", stable, "detached", color.display == nil)
        exit(ok && stable && color.display == nil ? 0 : 1)
    }
}
private extension NSScreen {
    var cgID: CGDirectDisplayID { deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID ?? 0 }
}
