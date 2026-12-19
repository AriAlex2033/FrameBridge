import Foundation
@main struct Rules {
    static func checkPreferences() {
        let suite = "FrameBridge.OutputTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let initial = OutputPreferences(defaults)
        precondition(initial.fps == 60 && initial.lowLatency && !initial.keepDesktop && !initial.hiDPI)
        precondition(defaults.object(forKey: "outputFPS") == nil)
        defaults.set(false, forKey: "lowLatency")
        defaults.set(true, forKey: "keepDesktop")
        defaults.set(true, forKey: "extensionHiDPI")
        for rate in [24, 30, 50, 59.94, 60, 0, 120] {
            defaults.set(rate, forKey: "outputFPS")
            let loaded = OutputPreferences(defaults)
            precondition(loaded.fps == (rate == 0 || rate == 120 ? 60 : rate))
            precondition(!loaded.lowLatency && loaded.keepDesktop && loaded.hiDPI)
        }
        print("PASS clean 60 fps, low latency on, keep desktop off, invalid rate fallback and retained preferences")
    }

    static func checkDesktopReturn() {
        var state = DesktopReturn.off
        // Launch, a parked display left behind by Mirror, and Keep off
        // must never start screen capture in response to an app switch.
        for (keep, live) in [(false, false), (false, true), (true, false)] {
            state.yield(to: 12, keeping: keep, liveExtension: live, foreground: true)
            precondition(!state.begin(editor: 12, front: 25, parked: true, verifiedIdle: true))
        }
        state.yield(to: 12, keeping: true, liveExtension: true, foreground: false)
        precondition(!state.canReturn(editor: 12, front: 25))
        var quick = state
        quick.didLeave(99)
        precondition(!quick.canReturn(editor: 12, front: 25))
        quick.didLeave(12)
        precondition(quick.canReturn(editor: 12, front: 25))
        precondition(!state.canReturn(editor: 12, front: nil))
        precondition(!state.canReturn(editor: 12, front: 12))
        precondition(state == .inEditor(12))
        for _ in 0..<5 {
            precondition(!state.canReturn(editor: 12, front: nil))
            precondition(state.canReturn(editor: 12, front: 25))
            precondition(!state.begin(editor: 12, front: 25, parked: true, verifiedIdle: false))
            // Resolve can come back while the asynchronous driver read is outstanding.
            precondition(!state.begin(editor: 12, front: 12, parked: true, verifiedIdle: true))
            precondition(state.begin(editor: 12, front: 25, parked: true, verifiedIdle: true))
            precondition(state.restoring && !state.begin(editor: 12, front: 25, parked: true, verifiedIdle: true))
            // A rapid switch back during capture startup keeps the intent.
            state.yield(to: 12, keeping: true, liveExtension: false, foreground: true)
            precondition(state == .inEditor(12))
        }
        var unplugged = state
        precondition(!unplugged.begin(editor: 12, front: 25, parked: false, verifiedIdle: true))
        precondition(unplugged == .off)
        var relaunched = state
        precondition(!relaunched.begin(editor: 99, front: 25, parked: true, verifiedIdle: true))
        precondition(relaunched == .off)
        precondition(state.begin(editor: nil, front: 25, parked: true, verifiedIdle: true))
        precondition(state == .restoring(12))
        print("PASS parked extension returns only after a real Resolve visit, confirmed idle card and valid retained display")
    }

    static func main() {
        checkDesktopReturn()
        func signal(_ rate: Int32, _ actual: Int32, p: Bool = true, psf: Bool = false,
                    a: Bool = true, ok: Bool = true) -> VideoSignal? {
            VideoSignal(requested: rate, actual: actual, progressive: p, psf: psf, levelA: a, verified: ok)
        }
        for rate: Int32 in [24, 30, 50, 5994, 60] {
            precondition(signal(rate, rate)?.levelA == (rate > 30))
            precondition(signal(rate, rate)?.label == "1080p SDR")
            precondition((signal(rate, rate, a: false) != nil) == (rate <= 30))
            precondition(signal(rate, rate, p: false) == nil && signal(rate, rate, psf: true) == nil)
            precondition(signal(rate, rate, ok: false) == nil && signal(rate, 0) == nil)
        }
        precondition(signal(60, 5994) == nil && signal(5994, 5994)?.name == "1080p59.94")
        precondition(signal(60, 60)?.name == "1080p60" && signal(0, 0) == nil)
        let fallback=VideoSignal(requested: 60, actual: 60, progressive: true, psf: false,
                                 levelA: true, verified: true, clockVerified: true)
        precondition(fallback?.label == "1080p SDR" && fallback?.clockVerified == true)
        precondition(fallback?.detail == L10n.text("逐行配置 %@ · SDR", "1080p60"))
        precondition(signal(60, 60)?.detail == L10n.text("驱动回读 %@ · SDR", "1080p60"))
        precondition(fallback?.note != signal(60, 60)?.note)
        // Existing statuses are re-rendered from their original messages.
        precondition(L10n.status("镜像 · 100% 🎬") == L10n.text("镜像 · %@", "100% 🎬"))
        precondition(L10n.status("镜像 · 所选显示器") == L10n.text("镜像 · %@", L10n.text("所选显示器")))
        precondition(L10n.status("Desktop Video 返回 0xDEADBEEF。") == L10n.text("Desktop Video 返回 %@。", "0xDEADBEEF"))
        precondition(L10n.status("驱动返回 1080i59.94。请检查 Desktop Video 设置，或改选较低帧率。") ==
                     L10n.text("驱动返回 %@。请检查 Desktop Video 设置，或改选较低帧率。", "1080i59.94"))
        precondition(L10n.status("屏幕采集已停止。SCStreamError") == L10n.text("屏幕采集已停止。%@", "SCStreamError"))
        precondition(L10n.status("NSException") == "NSException")
        var handoff = DesktopHandoff(editor: 12)
        precondition(!handoff.needsActivation(front: 12))
        precondition(!handoff.stable(front: 25, now: -1))
        precondition(!handoff.needsActivation(front: 12))
        handoff.receivedFrame()
        precondition(!handoff.needsActivation(front: 25))
        precondition(!handoff.stable(front: 25, now: 0))
        precondition(!handoff.stable(front: 25, now: 0.16))
        precondition(handoff.needsActivation(front: 12))
        precondition(!handoff.needsActivation(front: 12))
        precondition(!handoff.stable(front: 12, now: 0.2))
        precondition(!handoff.stable(front: nil, now: 0.3))
        precondition(!handoff.stable(front: 25, now: 0.40))
        precondition(handoff.stable(front: 25, now: 0.61))
        precondition(!handoff.stable(front: 12, now: 0.8))
        precondition(!handoff.needsActivation(front: 12))
        print("PASS cold attach waits for a stable foreground, single retry for original editor only")
        var r=Route()
        precondition(r.feed == .off)
        r.mode = .desktop
        precondition(r.feed == .desktop)
        r.yieldForLaunch(at: 0)
        precondition(r.feed == .off && r.mode == .resolve)
        r.finishLaunch(running: false)
        precondition(r.feed == .off)
        r.mode = .auto
        precondition(r.feed == .desktop)
        r.yieldForLaunch(at: 1)
        precondition(r.feed == .off && r.mode == .auto)
        r.finishLaunch(running: true)
        precondition(r.feed == .off)
        r.finishLaunch(running: false)
        precondition(r.feed == .desktop)
        r.testing=true
        precondition(r.feed == .bars)
        r.yieldForLaunch(at: 2)
        precondition(r.feed == .off && !r.testing)
        r.finishLaunch(running: false)
        r.sleeping=true
        precondition(r.feed == .off)
        r.sleeping=false
        precondition(r.feed == .desktop)
        checkPreferences()
        checkLaunchRecovery()
        checkManualHandoff()
        checkOutputPresentation()
        print("Routing checks passed")
    }

    static func checkManualHandoff() {
        var r = Route()
        r.resolveRunning = true
        r.mode = .auto
        precondition(!r.permitsDesktop(resolvePresent: true, verifiedIdle: true))
        r.mode = .desktop
        precondition(!r.permitsDesktop(resolvePresent: true, verifiedIdle: false))
        precondition(r.permitsDesktop(resolvePresent: true, verifiedIdle: true))
        r.resolveActivated(waitingForOutput: true)
        precondition(r.mode == .desktop && r.feed == .desktop)
        r.resolveActivated(waitingForOutput: false)
        precondition(r.mode == .resolve && r.feed == .off)
        r.mode = .desktop
        r.yieldForLaunch(at: 5)
        precondition(!r.permitsDesktop(resolvePresent: false, verifiedIdle: true))
        r.resolveActivated(waitingForOutput: true)
        precondition(!r.launching && r.feed == .off)
        r.mode = .desktop
        r.sleeping = true
        precondition(!r.permitsDesktop(resolvePresent: true, verifiedIdle: true))
        r.sleeping = false
        r.testing = true
        precondition(!r.permitsDesktop(resolvePresent: true, verifiedIdle: true))
        print("PASS manual handoff waits for driver, automatic and launch safeguards retained")
    }

    static func checkOutputPresentation() {
        var route = Route()
        route.mode = .desktop
        func output(_ phase: Phase, _ requested: UInt32, _ live: UInt32) -> OutputPresentation {
            OutputPresentation(route: route, phase: phase, requested: requested, live: live)
        }
        for phase: Phase in [.idle, .busy, .offline, .permission, .starting, .error, .stopping] {
            precondition(output(phase, 7, 0).waitingForMirror)
            precondition(output(phase, 7, 0).selectedMirror == 7)
            precondition(!output(phase, 0, 0).waitingForMirror)
        }
        precondition(!output(.running, 7, 7).waitingForMirror)
        precondition(output(.running, 0, 7).selectedMirror == 0)
        precondition(output(.stopping, 0, 7).selectedMirror == 0)
        precondition(output(.running, 9, 7).selectedMirror == 9)
        precondition(output(.running, 9, 7).waitingForMirror)
        route.mode = .resolve
        precondition(output(.idle, 7, 0).selectedMirror == 0)
        route.testing = true
        precondition(!output(.running, 7, 0).waitingForMirror)
        let report = L10n.text("本次输出 · 迟到 %@ · 丢帧 %@ · 跳过 %@", "5", "3", "7")
        for testing in [true, false] {
            let help = OutputPresentation.rateHelp(testing: testing, desktopFPS: 44.8, report: report,
                                                    depth: 3, latency: 38)
            precondition(help.contains(report))
            precondition(help.contains(L10n.text("当前输出缓冲 %@ 帧。", "3")))
            precondition(help.contains("38") == !testing)
        }
        print("PASS waiting mirror, source changes and playback counters")
    }

    static func checkLaunchRecovery() {
        var route = Route()
        route.mode = .auto

        // Cancelled before a process appeared. A retry gets its own grace period.
        route.yieldForLaunch(at: 10)
        precondition(!route.pollLaunch(at: 14, running: false, finished: false))
        route.yieldForLaunch(at: 14)
        precondition(!route.pollLaunch(at: 18.99, running: false, finished: false))
        precondition(route.launching && route.feed == .off)
        precondition(route.pollLaunch(at: 19, running: false, finished: false))
        precondition(!route.launching && !route.resolveRunning && route.feed == .desktop)
        precondition(!route.pollLaunch(at: 20, running: false, finished: false))

        // A slow launch is protected indefinitely, including a brief lookup gap.
        route.yieldForLaunch(at: 21)
        precondition(!route.pollLaunch(at: 22, running: true, finished: false))
        precondition(!route.pollLaunch(at: 300, running: true, finished: false))
        precondition(!route.pollLaunch(at: 301, running: false, finished: false))
        precondition(!route.pollLaunch(at: 303, running: true, finished: false))
        precondition(route.launching && route.feed == .off)
        // The process vanished without a termination notification.
        precondition(!route.pollLaunch(at: 307, running: false, finished: false))
        precondition(route.pollLaunch(at: 312, running: false, finished: false))
        precondition(route.feed == .desktop)

        // A missed didLaunch must leave the device with the live application.
        route.yieldForLaunch(at: 313)
        precondition(route.pollLaunch(at: 400, running: true, finished: true))
        precondition(!route.launching && route.resolveRunning && route.feed == .off)
        precondition(!route.pollLaunch(at: 410, running: false, finished: false))
        precondition(route.feed == .off)
        route.finishLaunch(running: false)
        precondition(route.feed == .desktop)

        // Clear a stale handoff in manual mode without overriding the user's choice.
        route.mode = .resolve
        route.yieldForLaunch(at: 420)
        precondition(route.pollLaunch(at: 425, running: false, finished: false))
        precondition(route.mode == .resolve && route.feed == .off && !route.launching)
        route.yieldForLaunch(at: 430)
        route.mode = .desktop
        precondition(route.feed == .off)
        precondition(route.pollLaunch(at: 435, running: false, finished: false))
        precondition(route.feed == .desktop)
    }
}
