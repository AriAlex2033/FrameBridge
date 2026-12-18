import AppKit
import CoreVideo
import Darwin
import Hardware
import VirtualDesktop

private struct TestFailure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

private func now() -> Double { ProcessInfo.processInfo.systemUptime }
private func ms(_ value: Double) -> String { String(format: "%.2f", value) }

private extension NSScreen {
    var testID: CGDirectDisplayID {
        deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }
}

// Online displays include mirror destinations that NSScreen omits.
private func online() throws -> Set<CGDirectDisplayID> {
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
        throw TestFailure("无法读取在线屏幕。")
    }
    let capacity = count + 8
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(capacity))
    guard CGGetOnlineDisplayList(capacity, &ids, &count) == .success, count < capacity else {
        throw TestFailure("无法确认屏幕列表。")
    }
    return Set(ids.prefix(Int(count)))
}

private func isBridge(_ id: CGDirectDisplayID) -> Bool {
    CGDisplayVendorNumber(id) == 0x4642 && CGDisplayModelNumber(id) == 0x1080 &&
        CGDisplaySerialNumber(id) == 1
}

// Closed by default, including during startup, between rounds, and at teardown.
// Check topology on the capture queue too, before crossing into the hardware API.
private final class FrameGate: @unchecked Sendable {
    let primary = CGMainDisplayID()
    private let lock = NSLock()
    private var allowed: CGDirectDisplayID?
    private var failure: String?

    func stop(_ reason: String) {
        lock.withLock {
            allowed = nil
            if failure == nil { failure = reason }
        }
    }
    func close() { lock.withLock { allowed = nil } }
    func open(_ id: CGDirectDisplayID) throws {
        try check(id)
        lock.withLock { if failure == nil { allowed = id } }
    }
    func check(_ id: CGDirectDisplayID) throws {
        if let problem = lock.withLock({ failure }) { throw TestFailure(problem) }
        guard CGMainDisplayID() == primary, id != primary, FBDesktopIsExtended(id) else {
            throw TestFailure("映桥屏已断开、处于镜像或主屏发生变化，停止输出。")
        }
    }
    func push(_ image: CVPixelBuffer, _ bt2020: Bool, _ pts: Double) {
        lock.withLock {
            guard let id = allowed else { return }
            guard CGMainDisplayID() == primary, id != primary, FBDesktopIsExtended(id) else {
                allowed = nil
                failure = "映桥屏已断开、处于镜像或主屏发生变化，已拦截该帧。"
                return
            }
            fbPushTimed(image, bt2020, pts)
        }
    }
}

@MainActor private final class Marker: NSView, NSWindowDelegate {
    var target: CGDirectDisplayID = 0
    var lostScreen: (() -> Void)?
    var title = ""
    var elapsed = 0.0
    func windowDidChangeScreen(_ notification: Notification) {
        guard let window, window.isVisible else { return }
        if window.screen?.testID != target || !FBDesktopIsExtended(target) {
            window.orderOut(nil)
            lostScreen?()
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        guard target != 0, FBDesktopIsExtended(target), window?.screen?.testID == target else { return }
        NSColor(srgbRed: 0.025, green: 0.07, blue: 0.15, alpha: 1).setFill()
        bounds.fill()
        let accent = NSColor(srgbRed: 0.18, green: 0.91, blue: 0.86, alpha: 1)
        accent.setFill()
        let phase = CGFloat(elapsed.truncatingRemainder(dividingBy: 1))
        NSRect(x: 160 + phase * 1560, y: 225, width: 40, height: 215).fill()
        NSRect(x: 160, y: 204, width: 1600, height: 4).fill()
        (title as NSString).draw(at: .init(x: 160, y: 780), withAttributes: [
            .font: NSFont.systemFont(ofSize: 56, weight: .semibold), .foregroundColor: NSColor.white
        ])
        (String(format: "%05d ms", Int(elapsed * 1000)) as NSString).draw(at: .init(x: 160, y: 525), withAttributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 170, weight: .bold), .foregroundColor: accent
        ])
    }
}

@main @MainActor
struct LatencyCheck {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let gate = FrameGate()
        let signals = [SIGINT, SIGTERM, SIGHUP].map { number -> DispatchSourceSignal in
            Darwin.signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { gate.stop("测试已中断，正在释放资源。") }
            source.resume()
            return source
        }
        Task { @MainActor in
            let ok = await run(gate)
            print(ok ? "PASS" : "FAIL")
            fflush(stdout)
            exit(ok ? 0 : 1)
        }
        withExtendedLifetime(signals) { app.run() }
    }

    private static func run(_ gate: FrameGate) async -> Bool {
        let args = CommandLine.arguments
        guard args.count <= 2, let rate = Int32(args.dropFirst().first ?? "30"),
              [Int32(24), 30, 50, 5994, 60].contains(rate) else {
            print("Usage: test-latency.sh [24|30|50|5994|60]")
            return false
        }
        guard DesktopSource.authorized else { print("未获得屏幕录制权限。"); return false }
        let activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "FrameBridge latency A/B")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        let source = DesktopSource()
        var owned: CGDirectDisplayID?
        var window: NSWindow?
        var passed = false
        do {
            let before = try online()
            print("rate=\(rate) before=\(before.count) main=\(gate.primary) warmup=1s measure=4s")
            guard !before.contains(where: isBridge) else {
                throw TestFailure("检测到既有映桥显示器，不能确认本次测试屏的归属。")
            }
            try await source.start(fps: rate == 5994 ? 60000.0 / 1001.0 : Double(rate),
                                   onFrame: { gate.push($0, $1, $2) },
                                   onError: { gate.stop($0) })
            let added = try online().subtracting(before).filter(isBridge)
            guard added.count == 1, let id = added.first else {
                throw TestFailure("无法确认新建的独立映桥屏，停止测试。")
            }
            owned = id
            try gate.check(id)
            guard source.color.display?.displayID == id else {
                throw TestFailure("当前采集源与新建的映桥屏不一致，未开启硬件输出。")
            }
            guard let screen = NSScreen.screens.first(where: { $0.testID == id }),
                  !NSScreen.screens.contains(where: { $0.testID != id && !$0.frame.intersection(screen.frame).isEmpty }) else {
                throw TestFailure("独立屏坐标不可用或与其他屏幕重叠。")
            }
            let marker = Marker(frame: NSRect(origin: .zero, size: screen.frame.size))
            marker.target = id
            marker.lostScreen = { gate.stop("测试窗口已离开映桥扩展屏。") }
            let w = NSWindow(contentRect: marker.bounds, styleMask: .borderless, backing: .buffered,
                             defer: false, screen: screen)
            window = w
            w.isReleasedWhenClosed = false
            w.ignoresMouseEvents = true
            w.animationBehavior = .none
            w.contentView = marker
            w.delegate = marker
            w.setFrame(screen.frame, display: false)
            try gate.check(id)
            guard w.frame == screen.frame else { throw TestFailure("测试窗口未能定位在扩展屏上。") }
            w.orderFrontRegardless()
            print("independent=true id=\(id) mainStable=\(gate.primary == CGMainDisplayID())")
            let fixed = try await measure(4, rate, gate, marker, source)
            let auto = try await measure(0, rate, gate, marker, source)
            print("fixedMinusAutoMs p50=\(ms(fixed.p50Ms-auto.p50Ms)) p95=\(ms(fixed.p95Ms-auto.p95Ms)) mean=\(ms(fixed.meanMs-auto.meanMs))")
            passed = true
        } catch {
            print("STOP \(error.localizedDescription)")
        }
        gate.close()
        window?.orderOut(nil)
        window?.close()
        window = nil
        await source.stop()
        if let id = owned {
            for _ in 0..<40 {
                if (try? online().contains(id)) == false && !NSScreen.screens.contains(where: { $0.testID == id }) { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        let removed = owned.map { id in
            (try? online().contains(id)) == false && !NSScreen.screens.contains(where: { $0.testID == id })
        } ?? false
        let stable = gate.primary == CGMainDisplayID()
        print("ownScreenRemoved=\(removed) mainStable=\(stable) after=\(NSScreen.screens.count)")
        return passed && removed && stable
    }

    private static func measure(_ depth: Int32, _ rate: Int32, _ gate: FrameGate,
                                _ marker: Marker, _ source: DesktopSource) async throws -> FBLatency {
        let label = depth == 4 ? "A-fixed4" : "B-auto"
        let id = marker.target
        @MainActor func validate() throws {
            try gate.check(id)
            guard source.color.display?.displayID == id, let screen = marker.window?.screen, screen.testID == id,
                  marker.window?.frame == screen.frame else {
                marker.window?.orderOut(nil)
                throw TestFailure("测试窗口已离开映桥扩展屏。")
            }
        }
        try validate()
        let state = fbStartWithDepth(rate, false, depth)
        guard state.result == FBSuccess else {
            throw TestFailure("\(label) hardware start=\(state.result.rawValue) code=\(state.code)")
        }
        var released = false
        defer {
            gate.close()
            if !released { print("\(label) emergencyDisable=\(fbStop())") }
        }
        try validate()
        try gate.open(id)
        @MainActor func animate(_ duration: Double) async throws -> Double {
            let start = now()
            while true {
                try validate()
                guard fbFailure() == 0 else { throw TestFailure("hardware failure=\(fbFailure())") }
                let elapsed = now()-start
                if elapsed >= duration { return elapsed }
                marker.elapsed = elapsed
                marker.needsDisplay = true
                try await Task.sleep(for: .milliseconds(16))
            }
        }
        marker.title = "映桥   /   \(label)   /   预热"
        _ = try await animate(1)
        let late = fbLate(), dropped = fbDropped(), skipped = fbSkipped()
        print("\(label) warmup depth=\(fbLatency().depth) late=\(late) dropped=\(dropped) skipped=\(skipped)")
        fflush(stdout)
        marker.title = "映桥   /   \(label)   /   采集到输出回调"
        fbResetLatency()
        let completed = fbCount(), updated = fbUpdated()
        let elapsed = try await animate(4)
        gate.close()
        let sent = fbCount()-completed
        // Keep the output alive until the final unique capture passes through
        // even at 24 Hz and depth 4. Duplicate frames never enter the histogram.
        try await Task.sleep(for: .milliseconds(260))
        try validate()
        let latency = fbLatency()
        let error = fbFailure()
        print("\(label) depth=\(latency.depth) elapsed=\(ms(elapsed)) completed=\(sent) fps=\(ms(Double(sent)/elapsed)) updated=\(fbUpdated()-updated) samples=\(latency.count)")
        print("\(label) ms p50=\(ms(latency.p50Ms)) p95=\(ms(latency.p95Ms)) mean=\(ms(latency.meanMs)) max=\(ms(latency.maxMs))")
        print("\(label) stageMs captureToPush=\(ms(latency.captureToPushMs)) pushToSchedule=\(ms(latency.pushToScheduleMs)) scheduleToCompletion=\(ms(latency.scheduleToCompletionMs))")
        print("\(label) late=\(fbLate()-late) dropped=\(fbDropped()-dropped) skipped=\(fbSkipped()-skipped) failure=\(error)")
        let stopping = now()
        let code = await Task.detached { fbStop() }.value
        released = true
        let releaseMs = (now()-stopping)*1000
        print("\(label) releaseMs=\(ms(releaseMs)) disable=\(code) flushed=\(fbFlushed()) busyFlags=\(fbInspect(rate).flags) mainStable=\(gate.primary == CGMainDisplayID())")
        fflush(stdout)
        guard code == 0, error == 0, sent > 0, latency.count > 3 else {
            throw TestFailure("\(label) 输出异常或有效延迟样本不足。")
        }
        return latency
    }
}
