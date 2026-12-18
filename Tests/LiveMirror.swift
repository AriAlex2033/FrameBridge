import AppKit
import VirtualDesktop
import CoreVideo

// No image storage, no hardware output. Test only the routing, image format
// and ownership of profile changes while native mirroring is switched live.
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
        do {
            try await source.start(fps: 30, mirror: 0, onFrame: { b,_,_ in reader.frame(b) },
                                   onError: { reader.fail($0) })
            guard let screen = color.display else { throw ColorFailure("Missing display") }
            let sink = screen.displayID
            @MainActor func confirm(_ input: CGDirectDisplayID, _ count: Int) async throws {
                for _ in 0..<90 {
                    try await Task.sleep(for: .milliseconds(80))
                    let (next, profile, failure) = reader.snapshot()
                    if let failure { throw ColorFailure(failure) }
                    guard next > count, observed == input, color.display?.displayID == sink,
                          CGDisplayMirrorsDisplay(sink) == input, !color.applying,
                          let live = color.verified, let data = try? Data(contentsOf: live), data == profile else { continue }
                    print("PASS sink",sink,"source",input,"raster 1920x1080",live.lastPathComponent)
                    fflush(stdout)
                    return
                }
                throw ColorFailure("Mirror wait failed for \(input), observed \(String(describing:observed)), actual \(CGDisplayMirrorsDisplay(sink))")
            }
            try await confirm(0, 0)
            let left = screens.map { CGDisplayBounds($0.id) }.min { $0.minX < $1.minX }!
            let testPoint = CGPoint(x: left.minX - CGDisplayBounds(sink).width, y: left.minY + 90)
            guard screen.move(to: testPoint) else { throw ColorFailure("Test placement failed") }
            try await Task.sleep(for:.milliseconds(600))
            let placed = CGDisplayBounds(sink).origin
            guard placed == testPoint else { throw ColorFailure("Unexpected placement") }
            print("arranged",placed)
            let start = reader.snapshot().0
            guard source.configureMirror(first) else { throw ColorFailure("Mirror request failed") }
            try await confirm(first, start)
            let change = reader.snapshot().0
            color.select(.custom(ProfileSpec(.dciP3)))
            try await confirm(first, change)
            for id in ids.dropFirst() + [0] {
                let origin = reader.snapshot().0
                // Simulate the native Displays pane, independent of the app controls.
                var config: CGDisplayConfigRef?
                guard CGBeginDisplayConfiguration(&config) == .success, let config else { throw ColorFailure("No display transaction") }
                guard FBDesktopIsOwned(sink), CGConfigureDisplayMirrorOfDisplay(config, sink, id) == .success else {
                    CGCancelDisplayConfiguration(config); throw ColorFailure("Native mirror request failed")
                }
                guard CGCompleteDisplayConfiguration(config, .forSession) == .success else { throw ColorFailure("Native mirror commit failed") }
                try await confirm(id, origin)
            }
            try await Task.sleep(for:.milliseconds(600))
            guard CGDisplayBounds(sink).origin == placed else { throw ColorFailure("Lost position leaving mirror") }
            print("PASS restored after mirror", placed)
            let last = reader.snapshot().0
            color.select(.reference)
            try await confirm(0,last)
            await source.stop()
            let reopened = DesktopSource(color: DisplayColor(defaults: prefs))
            try await Task.sleep(for:.milliseconds(750))
            try await reopened.start(fps:24, mirror:0, onFrame:{ b,_,_ in reader.frame(b) }, onError:{ reader.fail($0) })
            try await Task.sleep(for:.milliseconds(700))
            guard let again = reopened.color.display, CGDisplayBounds(again.displayID).origin == placed else {
                await reopened.stop()
                throw ColorFailure("Lost placement reopening")
            }
            print("PASS restored on reopen at new fps",again.displayID, CGDisplayBounds(again.displayID).origin)
            await reopened.stop()
            observed = nil
            try await Task.sleep(for:.milliseconds(750))
            try await source.start(fps:30, mirror:first, onFrame:{ b,_,_ in reader.frame(b) }, onError:{ reader.fail($0) })
            guard observed == first, let fresh = color.display,
                  CGDisplayMirrorsDisplay(fresh.displayID) == first else { throw ColorFailure("Mirror start failed") }
            print("PASS mirror on startup",first)
            success = true
        } catch { print("FAIL", error.localizedDescription) }
        if let screen = color.display {
            if CGDisplayMirrorsDisplay(screen.displayID) != 0 { _ = source.configureMirror(0) }
            color.select(.reference)
            try? await Task.sleep(for:.milliseconds(700))
        }
        await source.stop()
        prefs.removePersistentDomain(forName: suite)
        try? await Task.sleep(for:.milliseconds(500))
        let same = main == CGMainDisplayID() && before == screens.map { CGDisplayCopyColorSpace($0.id).copyICCData() as Data? }
        print("original profiles and main unchanged", same, "detached",color.display == nil)
        exit(same && success && color.display == nil ? 0 : 1)
    }
}
