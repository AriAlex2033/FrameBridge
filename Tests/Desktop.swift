import AppKit
import os
import VirtualDesktop
import Hardware

@MainActor final class CardView: NSView {
    var progress: CGFloat = 0
    override func draw(_ dirtyRect: NSRect) {
        NSColor(srgbRed:0.025,green:0.07,blue:0.15,alpha:1).setFill()
        bounds.fill()
        let cyan = NSColor(srgbRed:0.18,green:0.91,blue:0.86,alpha:1)
        cyan.setFill()
        NSBezierPath(roundedRect: .init(x:200,y:238,width:1520*progress,height:14),xRadius:7,yRadius:7).fill()
        for (label, size, y, tint) in [("映桥",140.0,576.0,NSColor.white),("FrameBridge   /   1920 × 1080",62.0,448.0,cyan),("独立扩展桌面测试",48.0,352.0,NSColor.white)] {
            (label as NSString).draw(at: NSPoint(x:200,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:size,weight:.medium),.foregroundColor:tint])
        }
        for i in 0..<12 {
            (i.isMultiple(of: 2) ? NSColor.white : NSColor.black).setFill()
            NSRect(x:1480+20*i,y:524,width:20,height:32).fill()
        }
    }

    // Test-only signature. Never send an unmarked desktop, even during preroll.
    nonisolated static func matches(_ frame: CVPixelBuffer) -> Bool {
        guard CVPixelBufferGetWidth(frame) == 1920, CVPixelBufferGetHeight(frame) == 1080,
              CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(frame) else { return false }
        let row = base.advanced(by: 540 * CVPixelBufferGetBytesPerRow(frame))
        var matches = 0
        for i in 0..<12 {
            let green = row.load(fromByteOffset: (1490 + 20*i)*4 + 1, as: UInt8.self)
            if i.isMultiple(of: 2) ? green > 210 : green < 40 { matches += 1 }
        }
        return matches >= 10 // A cursor can cover part of the strip.
    }
}
@main struct Check {
    static func online() -> Set<CGDirectDisplayID>? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 64)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(64, &ids, &count) == .success, count > 0, count < 64 else { return nil }
        return Set(ids.prefix(Int(count)))
    }
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await test() }
        app.run()
    }
    @MainActor static func test() async {
        let args=CommandLine.arguments
        let rate=Int32(args.dropFirst().first ?? "24") ?? 24
        let secs=min(120,max(1,Int(args.dropFirst(2).first ?? "10") ?? 10))
        let physical=CGMainDisplayID()
        let fps = rate == 5994 ? 60000.0/1001 : Double(rate)
        let initial = fbInspect(rate)
        guard let before = online(), !before.contains(where: FBDesktopIsOwned),
              DesktopSource.authorized, initial.result == FBSuccess, initial.known else {
            print("Requires screen recording permission, free hardware and no existing FrameBridge display.")
            exit(2)
        }
        let screens = Set(NSScreen.screens.map(\.cgID))
        let peers = before.map { ($0, CGDisplayBounds($0), CGDisplayMirrorsDisplay($0)) }
        func peersUnchanged() -> Bool {
            CGMainDisplayID() == physical && peers.allSatisfy { id, bounds, mirror in
                CGDisplayBounds(id) == bounds && CGDisplayMirrorsDisplay(id) == mirror
            }
        }
        let suite = "FrameBridge.DesktopCheck." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        for (key, value) in UserDefaults.standard.persistentDomain(forName: "com.arimac.FrameBridge") ?? [:]
        where key.hasPrefix("screenOrigin.") || key == "displayColor.v1" { prefs.set(value, forKey: key) }
        let activity=ProcessInfo.processInfo.beginActivity(options:[.userInitiatedAllowingIdleSystemSleep,.latencyCritical],reason:"FrameBridge output validation")
        let source=DesktopSource(color: DisplayColor(defaults: prefs))
        let route = OSAllocatedUnfairLock(initialState: CGDirectDisplayID(0))
        var started = false
        var window:NSWindow?
        var passed=false
        do {
            fbSetLowLatency(false)
            try await source.start(fps: fps, beforeOutput: { firstImage in
                guard let id = source.color.display?.displayID, !before.contains(id),
                      online() == before.union([id]), peersUnchanged(),
                      FBDesktopSourceID(id) == id, FBDesktopIsExtended(id),
                      let screen = NSScreen.screens.first(where: { $0.cgID == id }),
                      screen.frame.size == CGSize(width:1920, height:1080), screen.backingScaleFactor == 1
                else { throw CaptureFailure("No new independent 1080p desktop") }
                let rect = NSRect(origin: .zero, size: screen.frame.size)
                let w = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered,
                                 defer: false, screen: screen)
                window = w
                w.isReleasedWhenClosed = false
                w.setFrame(screen.frame, display: true)
                guard w.screen?.cgID == id, w.frame == screen.frame else { throw CaptureFailure("Wrong test screen") }
                w.contentView = CardView(frame: rect)
                w.orderFrontRegardless()
                for _ in 0..<100 {
                    try await Task.sleep(for: .milliseconds(20))
                    guard FBDesktopIsExtended(id), w.screen?.cgID == id, peersUnchanged(),
                          online() == before.union([id]) else { throw CaptureFailure("Display changed during startup") }
                    guard let (frame, bt2020) = firstImage(), CardView.matches(frame) else { continue }
                    let hw = fbStartWithFrame(rate, frame, bt2020)
                    started = hw.result == FBSuccess
                    print("screen=\(id) independent=true lowLatency=false start=\(hw.result.rawValue) rate=\(hw.actualRate)")
                    guard started, hw.verified, hw.actualRate == rate else { throw CaptureFailure("Output not verified") }
                    route.withLock { $0 = id }
                    return
                }
                throw CaptureFailure("No marked frame for preroll")
            }, onFrame: { frame, matrix, stamp in
                let id = route.withLock { $0 }
                guard id != 0 else { return }
                guard FBDesktopIsExtended(id), CardView.matches(frame) else {
                    route.withLock { $0 = 0 }
                    print("Blocked a frame without the expected test pattern or independent display")
                    return
                }
                fbPushTimed(frame, matrix, stamp)
            }, onError: { message in
                route.withLock { $0 = 0 }
                print("interrupted", message)
            })
            guard let id = source.color.display?.displayID, let card = window?.contentView as? CardView
            else { throw CaptureFailure("Test window lost") }
            try await Task.sleep(for:.milliseconds(800))
            let late=fbLate(), dropped=fbDropped(), skipped=fbSkipped(), flushed=fbFlushed(), updated=fbUpdated()
            print("prerollDropped=\(fbPrerollDropped())")
            print("warmup depth=\(fbLatency().depth) late=\(late) dropped=\(dropped) skipped=\(skipped) flushed=\(flushed)")
            let start=ProcessInfo.processInfo.systemUptime
            let origin=fbCount()
            fflush(stdout)
            for step in 0..<(secs*100) {
                let elapsed=ProcessInfo.processInfo.systemUptime-start
                guard route.withLock({ $0 }) == id, window?.screen?.cgID == id,
                      FBDesktopIsExtended(id), physical == CGMainDisplayID(), fbFailure() == 0
                else { throw CaptureFailure("Output interrupted") }
                if step.isMultiple(of: 30), !peersUnchanged() || online() != before.union([id]) {
                    throw CaptureFailure("Original display configuration changed")
                }
                if elapsed>=Double(secs) {break}
                card.progress=CGFloat(elapsed.truncatingRemainder(dividingBy:4)/4)
                card.needsDisplay=true
                try await Task.sleep(for:.milliseconds(16))
            }
            let time=ProcessInfo.processInfo.systemUptime-start
            let sent=fbCount()-origin, fresh=fbUpdated()-updated, depth=fbLatency().depth
            print("seconds=\(time) sent=\(sent) newSurfaces=\(fresh) depth=\(depth) fail=\(fbFailure())")
            print("late=\(fbLate()-late) dropped=\(fbDropped()-dropped) skipped=\(fbSkipped()-skipped) flushed=\(fbFlushed()-flushed)")
            passed = time >= Double(secs) && Double(sent) >= time * fps * 0.95 && Double(fresh) >= time * fps * 0.5
                && depth >= (fps > 30 ? 3 : 2) && fbFailure() == 0
                && fbDropped() == 0 && fbSkipped() == 0 && fbFlushed() == 0
        } catch { print("capture error:",error.localizedDescription) }
        route.withLock { $0 = 0 }
        let stopped = started ? fbStop() : 0
        window?.orderOut(nil)
        window?.close()
        await source.stop()
        ProcessInfo.processInfo.endActivity(activity)
        prefs.removePersistentDomain(forName: suite)
        func screensRestored() -> Bool {
            online() == before && peersUnchanged() && Set(NSScreen.screens.map(\.cgID)) == screens
        }
        for _ in 0..<40 {
            if screensRestored() {break}
            try? await Task.sleep(for:.milliseconds(100))
        }
        let final = fbInspect(rate)
        let restored = screensRestored()
        print("screensRestored=\(restored) disable=\(stopped) busy=\(final.flags)")
        let ok = passed && stopped == 0 && restored && final.known && final.result == FBSuccess
            && initial.levelA == final.levelA && initial.psf == final.psf
        print(ok ? "PASS" : "FAIL")
        exit(ok ? 0 : 4)
    }
}
private extension NSScreen {
    var cgID: CGDirectDisplayID { deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID ?? 0 }
}
