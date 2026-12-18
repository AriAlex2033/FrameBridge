import Foundation
@main struct Rules {
    static func main() {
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
        checkLaunchRecovery()
        checkOutputPresentation()
        print("Routing checks passed")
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
