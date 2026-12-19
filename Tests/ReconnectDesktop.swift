import AppKit
import CoreVideo
import VirtualDesktop

// Standalone, like LiveMirror. No DeckLink output. Leave any other virtual
// displays running and check that only the test display is created/destroyed.
// Verify the actual stream with alternating swatches drawn on our own display.
// No captures are saved and no windows are placed on other displays.
private final class ProbeReader: @unchecked Sendable {
    private let lock = NSLock()
    private var observed = -1
    private var failure: String?

    func fail(_ message: String) { lock.withLock { failure = message } }
    func result() -> (Int, String?) { lock.withLock { (observed, failure) } }

    func read(_ image: CVPixelBuffer) {
        guard CVPixelBufferGetWidth(image) == 1920, CVPixelBufferGetHeight(image) == 1080,
              CVPixelBufferGetPixelFormatType(image) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(image, .readOnly) == kCVReturnSuccess else {
            return fail("Unexpected capture format")
        }
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        guard let data = CVPixelBufferGetBaseAddress(image)?.assumingMemoryBound(to: UInt8.self) else { return }
        let stride = CVPixelBufferGetBytesPerRow(image)
        var counts = [0, 0, 0]
        for y in [453, 540, 627] {
            for x in [780, 960, 1140] {
                let p = data.advanced(by: y * stride + 4 * x)
                for channel in 0...2 where p[channel] > 190 &&
                    p[(channel + 1) % 3] < 100 && p[(channel + 2) % 3] < 100 {
                    counts[channel] += 1
                }
            }
        }
        lock.withLock { observed = counts.firstIndex { $0 >= 7 } ?? -1 }
    }
}

private struct State: Equatable {
    let id: CGDirectDisplayID
    let main, active, mirrored: Bool
    let frame: CGRect
    let pixelWidth, pixelHeight: Int
    let signal: ExternalSignal?
    let refresh: Double?
    let icc: Data?
    init(_ id: CGDirectDisplayID) {
        self.id = id
        main = CGDisplayIsMain(id) != 0
        active = CGDisplayIsActive(id) != 0
        mirrored = CGDisplayIsInMirrorSet(id) != 0
        frame = CGDisplayBounds(id)
        // CGDisplayCopyDisplayMode can be nil for the first virtual display
        // when a second one is attached. Compare phone identity and bounds.
        let mode = MirrorSelection.isPhone(id) ? nil : CGDisplayCopyDisplayMode(id)
        signal = ExternalSignal.read(id, mode?.ioDisplayModeID)
        refresh = mode?.refreshRate
        pixelWidth = mode?.pixelWidth ?? 0
        pixelHeight = mode?.pixelHeight ?? 0
        icc = CGDisplayCopyColorSpace(id).copyICCData() as Data?
    }

    static func online() throws -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        var list = [CGDirectDisplayID](repeating: 0, count: 64)
        guard CGGetOnlineDisplayList(64, &list, &count) == .success, count > 0 else {
            throw ColorFailure("Cannot read the active display list")
        }
        return list.prefix(Int(count)).sorted()
    }
}

@main @MainActor struct ReconnectDesktop {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await run() }
        app.run()
    }

    static func run() async {
        guard DesktopSource.authorized else { print("Missing screen capture permission"); exit(2) }
        let suite = "FrameBridge.ReconnectTests." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        let original = UserDefaults.standard.persistentDomain(forName: "com.arimac.FrameBridge")
        if let selected = original?["displayColor.v1"] { prefs.set(selected, forKey: "displayColor.v1") }
        let source = DesktopSource(color: DisplayColor(defaults: prefs))
        var ok = false
        do {
            let ids = try State.online()
            guard !ids.contains(where: FBDesktopIsOwned) else { throw ColorFailure("Stop the existing FrameBridge output first") }
            let before = ids.map(State.init)
            print("Initially online", ids, "phone peers", ids.filter(MirrorSelection.isPhone))
            // A different application may take the card after preflight.
            // On a rejected activation there must be no delivery or leaked display.
            enum Activation: Error { case busy }
            let rejected = ProbeReader()
            do {
                try await source.start(fps: 60, beforeOutput: { firstImage in
                    guard let (image, _) = firstImage(), CVPixelBufferGetWidth(image) == 1920,
                          CVPixelBufferGetHeight(image) == 1080 else {
                        throw ColorFailure("Missing validated preroll image")
                    }
                    try await Task.sleep(for: .milliseconds(100))
                    throw Activation.busy
                }, onFrame: { _, _, _ in rejected.fail("Frame sent before card acquisition") },
                   onError: { rejected.fail($0) })
                throw ColorFailure("Rejected activation unexpectedly succeeded")
            } catch Activation.busy {}
            for _ in 0..<30 {
                if try State.online() == ids { break }
                try await Task.sleep(for: .milliseconds(55))
            }
            guard try State.online() == ids, before == ids.map(State.init), rejected.result().1 == nil
            else { throw ColorFailure("Rejected activation did not unwind cleanly") }
            print("PASS rejected activation, no early delivery, all displays restored")
            for (index, hiDPI) in [false, true, false, true, false].enumerated() {
                let fps: Double = [24, 60, 50, 60000.0 / 1001, 30][index]
                let reader = ProbeReader()
                var input: CGDirectDisplayID?
                source.onInput = { input = $0 }
                try await source.start(fps: fps, mirror: index == 0 ? nil : 0, hiDPI: hiDPI,
                    onFrame: { image, _, _ in reader.read(image) }, onError: { reader.fail($0) })
                guard let display = source.color.display, input == 0, FBDesktopIsExtended(display.displayID),
                      let mode = CGDisplayCopyDisplayMode(display.displayID),
                      let screen = NSScreen.screens.first(where: {
                          ($0.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID) == display.displayID
                      }) else { throw ColorFailure("No independent screen") }
                print("cycle", index+1, "id", display.displayID, "Hz", fps, "requested 2x", hiDPI,
                      "points", mode.width, mode.height, "pixels", mode.pixelWidth, mode.pixelHeight,
                      "scale", screen.backingScaleFactor)
                fflush(stdout)
                guard mode.pixelWidth == 1920, mode.pixelHeight == 1080,
                      mode.width == (hiDPI ? 960 : 1920), mode.height == (hiDPI ? 540 : 1080),
                      screen.backingScaleFactor == (hiDPI ? 2 : 1), display.hiDPIActive == hiDPI else {
                    throw ColorFailure("Incorrect mode readback")
                }
                let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                    backing: .buffered, defer: false)
                defer { panel.orderOut(nil) }
                panel.ignoresMouseEvents = true
                panel.level = .floating
                panel.setFrame(screen.frame, display: true)
                panel.colorSpace = .sRGB
                let colors = [NSColor.blue, .green, .red]
                for channel in [2, 1, 0] {
                    let patch = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
                    patch.wantsLayer = true
                    patch.layer?.backgroundColor = colors[channel].cgColor
                    panel.contentView = patch
                    panel.backgroundColor = colors[channel]
                    panel.orderFrontRegardless()
                    panel.display()
                    for _ in 0..<40 {
                        try await Task.sleep(for: .milliseconds(55))
                        let (color, failure) = reader.result()
                        if let failure { throw ColorFailure(failure) }
                        if color == channel { break }
                    }
                    guard reader.result().0 == channel, input == 0,
                          FBDesktopIsExtended(display.displayID), before == ids.map(State.init) else {
                        print("expected",channel,"observed",reader.result(),"input",String(describing:input),"independent",FBDesktopIsExtended(display.displayID),"window on sink", panel.screen == screen)
                        for (a,b) in zip(before,ids.map(State.init)) where a != b {
                            print("changed",a.id,"rect",a.frame,b.frame,"ICC same",a.icc==b.icc,"active",b.active,"mirrored",b.mirrored)
                        }
                        throw ColorFailure("Wrong capture source, unexpected mirror or another screen changed")
                    }
                }
                panel.orderOut(nil)
                let id = display.displayID
                await source.stop()
                for _ in 0..<30 where CGDisplayIsOnline(id) != 0 {
                    try await Task.sleep(for: .milliseconds(55))
                }
                guard try State.online() == ids, before == ids.map(State.init) else {
                    throw ColorFailure("Display list, arrangement or profiles changed on disconnect")
                }
                print("PASS independent RGB samples, 1920x1080 output, all other screens unchanged")
                fflush(stdout)
            }
            ok = true
        } catch { print("FAIL", error.localizedDescription) }
        await source.stop()
        prefs.removePersistentDomain(forName: suite)
        exit(ok ? 0 : 1)
    }
}
