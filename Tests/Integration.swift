import AppKit
import Hardware
import VirtualDesktop

@main @MainActor struct Integration {
    static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await test() }
        app.run()
    }

    static func test() async {
        if CommandLine.arguments.contains("--handoff") {
            await manualHandoff()
            return
        }
        if CommandLine.arguments.contains("--signal") {
            await testSignal()
            return
        }
        let controller=Controller()
        let origin=ProcessInfo.processInfo.systemUptime
        func log(_ action:String) {
            let s=fbInspect(24)
            let focused=NSWorkspace.shared.frontmostApplication?.bundleIdentifier=="com.blackmagic-design.DaVinciResolve"
            let screens=NSScreen.screens.filter{ FBDesktopIsExtended($0.deviceDescription[.init("NSScreenNumber")] as? UInt32 ?? 0) }.count
            print(String(format:"%7.3f",ProcessInfo.processInfo.systemUptime-origin),action,controller.mode,controller.phase,"focusResolve=\(focused) busy=\(s.flags) mode=\(String(s.mode,radix:16)) pixel=\(String(s.pixel,radix:16)) own=\(screens) frames=\(fbCount()) new=\(fbUpdated()) err=\(fbFailure())",controller.status)
            fflush(stdout)
        }
        func wait(_ seconds:Double) async {try? await Task.sleep(for:.seconds(seconds))}
        controller.onTransition={ _ in log("event") }
        await wait(1)
        log("default")
        guard DesktopSource.authorized else { print("permission missing");exit(2) }
        if CommandLine.arguments.contains("--lifetime") {
            controller.select(.auto)
            var opened=false, released=false, resumed=false
            var last = ""
            for _ in 0..<360 {
                await wait(0.5)
                let s=fbInspect(24)
                let live=controller.phase == .running && fbUpdated()>0
                if live && !released { opened=true }
                if opened && (s.flags & 2) == 2 && s.pixel==0x76323130 && controller.phase == .idle { released=true }
                if released && live { resumed=true }
                let line="\(controller.phase) \(s.pixel) \(s.flags)"
                if line != last {log("check");last=line}
                if resumed {await wait(3);break}
            }
            await controller.finish()
            await wait(1)
            log("finished")
            print("desktop=\(opened) handoff=\(released) resumed=\(resumed)")
            exit(resumed ? 0 : 4)
        }
        controller.select(.desktop)
        await wait(5)
        log("desktop")
        controller.select(.resolve)
        await wait(5)
        log("resolve")
        controller.select(.desktop)
        await wait(4)
        log("desktop2")
        controller.select(.resolve)
        await wait(5)
        log("resolve2")
        controller.select(.auto)
        await wait(2)
        log("auto")
        if CommandLine.arguments.contains("--observe") {
            for _ in 0..<30 {await wait(1);log("observe")}
        }
        await controller.finish()
        await wait(0.5)
        log("finished")
        exit(0)
    }

    // Start with a test project driving the card. Release it in Resolve
    // after the waiting message. Never open, change or close a project here.
    static func manualHandoff() async {
        let editorID = "com.blackmagic-design.DaVinciResolve"
        func editorOpen() -> Bool {
            NSRunningApplication.runningApplications(withBundleIdentifier: editorID).contains { !$0.isTerminated }
        }
        let state = fbInspect(60)
        guard editorOpen(), state.known, state.result == FBBusy,
              DesktopSource.authorized, let before = Arrangement.Peer.snapshot() else {
            print("Requires an open editor test project driving the card and no FrameBridge screen.")
            exit(2)
        }
        func signals() -> [UInt32: ExternalSignal] {
            var value = [UInt32: ExternalSignal]()
            for (id, peer) in before { value[id] = ExternalSignal.read(id, peer.mode) }
            return value
        }
        let links = signals()
        let suite = "FrameBridge.ManualHandoff." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        for (key, value) in UserDefaults.standard.persistentDomain(forName: "com.arimac.FrameBridge") ?? [:]
        where key.hasPrefix("screenOrigin.") || key.hasPrefix("signal.") || key == "displayColor.v1" {
            prefs.set(value, forKey: key)
        }
        prefs.set(60.0, forKey: "outputFPS")
        prefs.set(true, forKey: "keepDesktop")
        let unit = Controller(defaults: prefs)
        let start = ProcessInfo.processInfo.systemUptime
        unit.onTransition = { phase in
            print(String(format: "%.2f", ProcessInfo.processInfo.systemUptime-start), phase, unit.status)
            fflush(stdout)
        }
        func waitUntil(_ n: Int, _ ready: () -> Bool) async -> Bool {
            for _ in 0..<n {
                try? await Task.sleep(for: .milliseconds(100))
                if !editorOpen() || unit.phase == .error || unit.phase == .offline { return false }
                if ready() { return true }
            }
            return false
        }
        var passed = false
        do {
            unit.select(.desktop)
            guard await waitUntil(50, { unit.phase == .busy }),
                  Arrangement.Peer.snapshot() == before, fbInspect(60).result == FBBusy else {
                throw ColorFailure("Expected a busy card and no new screen")
            }
            print("Waiting for the editor to release the card. Keep Resolve running.")
            fflush(stdout)
            guard await waitUntil(1800, { unit.phase == .running && fbUpdated() > 0 }),
                  let id = unit.color.display?.displayID, unit.signal?.rate == 60,
                  Arrangement.Peer.snapshot(excluding: id) == before, links == signals() else {
                throw ColorFailure("Manual request failed to acquire released hardware")
            }
            unit.select(.resolve)
            guard await waitUntil(60, { unit.phase == .idle }), FBDesktopIsExtended(id),
                  unit.color.display == nil, unit.signal == nil else {
                throw ColorFailure("Did not park the extended desktop")
            }
            try await Task.sleep(for: .milliseconds(500))
            unit.select(.desktop)
            guard await waitUntil(150, { unit.phase == .running && fbUpdated() > 0 }),
                  unit.color.display?.displayID == id, unit.signal?.rate == 60, links == signals() else {
                throw ColorFailure("Did not reuse the parked desktop")
            }
            passed = true
        } catch { print("FAIL", error.localizedDescription) }
        unit.onTransition = nil
        await unit.finish()
        prefs.removePersistentDomain(forName: suite)
        let restored = await waitUntil(50) { Arrangement.Peer.snapshot() == before && links == signals() }
        let ok = passed && restored && fbInspect(60).result == FBSuccess
        print(ok ? "PASS editor open, manual acquisition, park, resume, teardown" : "FAIL handoff")
        exit(ok ? 0 : 1)
    }

    // Exercise the actual app controller. Keep the user's selected rate,
    // HiDPI setting and saved positions in a separate preferences suite.
    static func testSignal() async {
        func online() -> [UInt32] {
            var ids = [UInt32](repeating: 0, count: 64)
            var count: UInt32 = 0
            guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
            return Array(ids.prefix(Int(count)))
        }
        let before = online()
        let primary = CGMainDisplayID()
        let phones = before.filter { CGDisplayVendorNumber($0) == 0x4d44 }
        let phoneRects = phones.map { CGDisplayBounds($0) }
        let initial = fbInspect(60)
        guard !before.isEmpty, !before.contains(where: FBDesktopIsOwned),
              DesktopSource.authorized, initial.result == FBSuccess, initial.known else {
            print("Requires free hardware, no existing FrameBridge extension and screen recording permission.")
            exit(2)
        }
        let suite = "FrameBridge.SignalCheck." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        for (key, value) in UserDefaults.standard.persistentDomain(forName: "com.arimac.FrameBridge") ?? [:]
        where key.hasPrefix("screenOrigin.") || key == "displayColor.v1" { prefs.set(value, forKey: key) }
        prefs.set(60.0, forKey: "outputFPS")
        let normal = CommandLine.arguments.contains("--normal")
        prefs.set(!normal, forKey: "lowLatency")
        let unit = Controller(defaults: prefs)
        precondition(unit.lowLatency == !normal)
        let token = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                                                           reason: "映桥双屏测试")
        func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
        func checkDisplays() throws {
            guard CGMainDisplayID() == primary, phones.map({CGDisplayBounds($0)}) == phoneRects,
                  phones.allSatisfy({ CGDisplayIsOnline($0) != 0 && CGDisplayIsInMirrorSet($0) == 0 })
            else { throw ColorFailure("原有显示器状态改变") }
        }
        func confirm(_ high: Bool, rate: Int32) async throws {
            for _ in 0..<180 {
                await wait(80)
                if unit.phase == .error || unit.phase == .permission || unit.phase == .offline {
                    throw ColorFailure(unit.status + " " + unit.detail)
                }
                guard unit.phase == .running, let d = unit.color.display,
                      let mode = CGDisplayCopyDisplayMode(d.displayID),
                      d.hiDPIActive == high, unit.signal?.rate == rate, fbUpdated() > 0 else { continue }
                try checkDisplays()
                guard unit.canTime, mode.pixelWidth == 1920, mode.pixelHeight == 1080,
                      mode.width == (high ? 960 : 1920), mode.height == (high ? 540 : 1080),
                      FBDesktopSourceID(d.displayID) == d.displayID else {
                    throw ColorFailure("Unexpected mode, scale or mirror input")
                }
                print(unit.signal?.detail ?? "-", unit.status, "raster", mode.pixelWidth, mode.pixelHeight,
                      "logical", mode.width, mode.height, "hz", mode.refreshRate,
                      "phone screens",phones.count,"independent",unit.mirrorID == 0)
                fflush(stdout)
                return
            }
            throw ColorFailure("timeout " + unit.status + " " + unit.detail)
        }
        var ok = false
        do {
            await wait(400)
            unit.select(.desktop)
            try await confirm(false,rate:60)
            unit.toggleClock()
            guard unit.timing else { throw ColorFailure(unit.clockError ?? "Missing clock") }
            await wait(700)
            let start = fbUpdated()
            let count = fbCount()
            let late = fbLate(), drop = fbDropped(), skipped = fbSkipped()
            let duration = CommandLine.arguments.contains("--photo") ? 60 :
                (CommandLine.arguments.contains("--sustained") ? 20 : 4)
            var lastLatency = fbLatency()
            let began = ProcessInfo.processInfo.systemUptime
            for step in 1...(duration * 5) {
                await wait(200)
                try checkDisplays()
                if !unit.timing { break }
                if step.isMultiple(of: 5) {
                    let current = fbLatency()
                    if current.count > lastLatency.count {
                        let total = current.meanMs * Double(current.count)
                        let previous = lastLatency.meanMs * Double(lastLatency.count)
                        let interval = (total - previous) / Double(current.count - lastLatency.count)
                        print("clock", step / 5, "depth", current.depth, "meanMs", String(format: "%.2f", interval),
                              "late", fbLate(), "dropped", fbDropped(), "skipped", fbSkipped())
                    }
                    lastLatency = current
                }
            }
            let elapsed = ProcessInfo.processInfo.systemUptime - began
            let clockTitles = [L10n.text("主屏"), L10n.text("监视器")]
            let windows = NSApp.windows.filter { $0.isVisible && clockTitles.contains($0.title) }
            let windowIDs = Set(windows.compactMap { $0.screen?.deviceDescription[.init("NSScreenNumber")] as? UInt32 })
            let timing = fbLatency()
            print("windows",windows.count,"fps",Double(fbCount()-count)/elapsed,"new",fbUpdated()-start,
                  "late",fbLate()-late,"dropped",fbDropped()-drop,"skipped",fbSkipped()-skipped,
                  "depth",timing.depth,"captureToDriverMs",timing.meanMs)
            guard windowIDs == [primary, unit.color.display?.displayID ?? 0],
                  fbUpdated() > start+5, fbFailure() == 0 else { throw ColorFailure("Clock output interrupted") }
            let original = unit.color.display?.displayID
            print("lowLatency", unit.lowLatency, unit.playbackReport ?? "-")
            guard !normal || timing.depth >= 3 else { throw ColorFailure("Normal playback buffer too small") }
            for low in [normal, !normal] {
                let previous = fbCount()
                unit.setLowLatency(low)
                for _ in 0..<40 {
                    await wait(100)
                    if fbLatency().depth == (low ? 2 : 3) && fbCount() > previous + 10 { break }
                }
                let depth = fbLatency().depth
                print("lowLatency", low, "depth", depth, "continuedFrames", fbCount() - previous)
                guard unit.timing, unit.phase == .running, unit.color.display?.displayID == original,
                      prefs.bool(forKey: "lowLatency") == low, fbFailure() == 0,
                      fbCount() > previous + 10, depth == (low ? 2 : 3) else {
                    throw ColorFailure("切换延迟偏好后输出或缓冲异常")
                }
                try checkDisplays()
            }
            unit.setHiDPI(true)
            try await confirm(true,rate:60)
            guard unit.timing else { throw ColorFailure("Clock did not resume") }
            await wait(1300)
            unit.toggleClock()
            unit.select(.resolve)
            for _ in 0..<115 {
                await wait(90)
                if unit.phase == .idle, !online().contains(where: FBDesktopIsOwned) { break }
            }
            guard !unit.timing, unit.phase == .idle, unit.signal == nil, fbInspect(60).result == FBSuccess else {
                throw ColorFailure("Release failed")
            }
            try checkDisplays()
            unit.setHiDPI(false)
            unit.setFPS(30)
            unit.select(.desktop)
            try await confirm(false,rate:30)
            await wait(900)
            try checkDisplays()
            guard unit.canTime else { throw ColorFailure("Late mirror association") }
            ok = true
        } catch { print("FAIL",error.localizedDescription) }
        await unit.finish()
        await wait(750)
        prefs.removePersistentDomain(forName: suite)
        ProcessInfo.processInfo.endActivity(token)
        let final = fbInspect(60)
        let restored = (try? checkDisplays()) != nil && !online().contains(where: FBDesktopIsOwned)
            && final.result == FBSuccess && final.psf == initial.psf && final.levelA == initial.levelA
        print("display and SDI settings restored",restored, ok && restored ? "PASS" : "FAIL")
        exit(ok && restored ? 0 : 4)
    }
}
