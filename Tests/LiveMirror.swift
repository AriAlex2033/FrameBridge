import AppKit
import VirtualDesktop
import CoreVideo

// No image storage, no hardware output. Test only the routing, image format
// and ownership of profile changes when switching sources and reusing a desktop.
private final class MirrorCheck: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    private var error: String?
    private var profile = Data()
    func frame(_ buffer: CVPixelBuffer) {
        lock.withLock {
            guard CVPixelBufferGetWidth(buffer) == 1920, CVPixelBufferGetHeight(buffer) == 1080,
                  let attachment = CVBufferCopyAttachment(buffer, kCVImageBufferCGColorSpaceKey, nil),
                  let data = (attachment as! CGColorSpace).copyICCData() as Data? else {
                error = "Invalid raster or missing ICC"; return
            }
            count += 1
            profile = data
        }
    }
    func fail(_ message: String) { lock.withLock { error = message } }
    func snapshot() -> (Int, Data, String?) { lock.withLock { (count,profile,error) } }
}

@main @MainActor struct MirrorSmoke {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await test() }
        app.run()
    }
    static func test() async {
        guard DesktopSource.authorized else { print("permission missing"); exit(2) }
        let main = CGMainDisplayID()
        let screens = MirrorTarget.screens
        let before = screens.map { CGDisplayCopyColorSpace($0.id).copyICCData() as Data? }
        // Do not enroll a phone running More Display in a Quartz mirror set.
        let ids = Array(screens.filter { CGDisplayVendorNumber($0.id) != 0x4d44 }.prefix(2).map(\.id))
        guard let first = ids.first else { exit(2) }
        let suite = "FrameBridge.MirrorTests." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        let color = DisplayColor(defaults: prefs)
        let reader = MirrorCheck(), source = DesktopSource(color: color)
        var observed: CGDirectDisplayID?
        source.onInput = { id in observed = id; print("input",id) }
        var success = false
        let rectangles = screens.map { CGDisplayBounds($0.id) }
        let modes = screens.map { CGDisplayCopyDisplayMode($0.id)?.ioDisplayModeID }
        func signals() -> [ExternalSignal?] {
            zip(screens, modes).map { ExternalSignal.read($0.0.id, $0.1) }
        }
        let originalSignals = signals()
        func extensions() -> [UInt32] {
            var ids = [UInt32](repeating: 0, count: 32)
            var count: UInt32 = 0
            _ = CGGetOnlineDisplayList(32, &ids, &count)
            return ids.prefix(Int(count)).filter(FBDesktopIsOwned)
        }
        guard extensions().isEmpty else { print("Release the active desktop first"); exit(2) }
        var largestGap = 0.0
        var lastTick = ProcessInfo.processInfo.systemUptime
        let pulse = Timer(timeInterval: 0.01, repeats: true) { _ in
            MainActor.assumeIsolated {
                let now = ProcessInfo.processInfo.systemUptime
                largestGap = max(largestGap, now - lastTick)
                lastTick = now
            }
        }
        RunLoop.main.add(pulse, forMode: .common)
        func confirm(_ input: UInt32, _ count: Int, _ sink: UInt32?) async throws {
            for _ in 0..<110 {
                try await Task.sleep(for: .milliseconds(70))
                let (next, profile, failure) = reader.snapshot()
                if let failure { throw ColorFailure(failure) }
                let live = input == 0 ? color.verified.flatMap { try? Data(contentsOf: $0) }
                                      : color.mirrorSpace?.copyICCData() as Data?
                guard next > count, observed == input, !color.applying, profile == live,
                      color.display?.displayID == (input == 0 ? sink : nil),
                      extensions() == (sink.map { [$0] } ?? []) else { continue }
                guard screens.map({CGDisplayBounds($0.id)}) == rectangles,
                      screens.map({CGDisplayCopyDisplayMode($0.id)?.ioDisplayModeID}) == modes,
                      signals() == originalSignals,
                      before == screens.map({CGDisplayCopyColorSpace($0.id).copyICCData() as Data?}),
                      CGMainDisplayID() == main, sink.map({FBDesktopIsExtended($0)}) ?? true
                    else { throw ColorFailure("Other screen geometry, profile or mode changed") }
                print("PASS", input, "extensions",extensions(),"raster 1920x1080, profile verified")
                fflush(stdout)
                return
            }
            throw ColorFailure("Timeout for source \(input), observed \(String(describing: observed))")
        }
        func start(_ id: UInt32) async throws {
            observed = nil
            try await source.start(fps: 60, mirror: id, onFrame: { b,_,_ in reader.frame(b) },
                                   onError: { reader.fail($0) })
        }
        func switchTo(_ id: UInt32, _ sink: UInt32?) async throws {
            let count = reader.snapshot().0
            observed = nil
            let began = ProcessInfo.processInfo.systemUptime
            guard source.configureMirror(id) else { throw ColorFailure("Source unavailable") }
            let ms = (ProcessInfo.processInfo.systemUptime - began) * 1000
            print("request (ms)", ms)
            try await confirm(id, count, sink)
        }
        do {
            try await start(first)
            try await confirm(first, 0, nil)
            let change = reader.snapshot().0
            color.select(.custom(ProfileSpec(.dciP3)))
            try await confirm(first, change, nil)
            for id in ids.dropFirst() { try await switchTo(id, nil) }
            color.select(.reference)
            await source.stop()
            source.keepDesktop = true
            try await start(0)
            guard let sink = color.display?.displayID else { throw ColorFailure("Missing extension") }
            try await confirm(0, 0, sink)
            let position = CGDisplayBounds(sink)
            try await switchTo(first, sink)
            try await switchTo(0, sink)
            await source.stop(keepScreen: true)
            try await start(0)
            try await confirm(0, 0, sink)
            guard position == CGDisplayBounds(sink) else { throw ColorFailure("Lost position") }
            source.keepDesktop = false
            try await switchTo(first, nil)
            if !source.configureMirror(0) { throw ColorFailure("Extend request failed") }
            for _ in 0..<100 {
                try await Task.sleep(for: .milliseconds(80))
                if observed == 0 { break }
            }
            guard let fresh = color.display?.displayID else { throw ColorFailure("No restored screen") }
            try await confirm(0, 0, fresh)
            print("Largest main run loop interval (ms)", largestGap * 1000)
            success = true
        } catch { print("FAIL", error.localizedDescription) }
        pulse.invalidate()
        await source.stop()
        try? await Task.sleep(for: .milliseconds(700))
        success = success && extensions().isEmpty && color.mirrorSpace == nil
        prefs.removePersistentDomain(forName: suite)
        try? await Task.sleep(for:.milliseconds(500))
        let same = main == CGMainDisplayID() && before == screens.map { CGDisplayCopyColorSpace($0.id).copyICCData() as Data? }
        print("original profiles and main unchanged", same, "detached",color.display == nil)
        exit(same && signals() == originalSignals && success && color.display == nil ? 0 : 1)
    }
}
