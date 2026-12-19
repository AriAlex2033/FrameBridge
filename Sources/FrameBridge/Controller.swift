import AppKit
import Combine
import Hardware
import VirtualDesktop

// Serialize SDK entry points without ever doing synchronous playback on the UI thread.
private actor Card {
    func inspect(_ rate: Int32) -> FBState { fbInspect(rate) }
    func readOutput() -> FBState { fbReadOutput() }
    func start(_ rate: Int32, firstImage: FirstImage?) throws -> FBState {
        guard let firstImage else { return fbStart(rate, true) }
        guard let (frame, bt2020) = firstImage() else {
            throw CaptureFailure("等待视频输出期间显示器发生变化，请重新连接。")
        }
        return fbStartWithFrame(rate, frame, bt2020)
    }
    func release() -> UInt32 { fbStop() }
}

@MainActor final class Controller: ObservableObject {
    private static let resolveID = "com.blackmagic-design.DaVinciResolve"
    private let card = Card()
    private let source: DesktopSource
    private let clock = LatencyClock()
    private var resumeClock = false
    private var activeHiDPI = false
    var color: DisplayColor { source.color }
    private var subscriptions = Set<AnyCancellable>()
    private var monitoring: Task<Void, Never>?
    private var pending: Task<Void, Never>?
    private var epoch = 0
    private var resolveRequested = false
    private var activeFeed = Feed.off
    private var activeRate: Int32 = 0
    // Zero is an explicit independent desktop. A stale mirror target is
    // never inherited from another session or a recycled display number.
    @Published private var requestedInput: CGDirectDisplayID = 0
    private var requestedName: String?
    private var lastPendingName: String?
    private var requestedUUID: CFUUID?
    @Published private(set) var mirrorID: CGDirectDisplayID = 0
    @Published private(set) var outputs = MirrorTarget.screens
    @Published private(set) var latency: Double = 0
    private var sampleTime = 0.0
    private var sampleFrames: UInt64 = 0
    private var sampleUpdates: UInt64 = 0
    private var latencyCount: UInt64 = 0
    private var latencyTotal = 0.0
    private var lastProgress = 0.0
    private var failureText: String?
    private var lastQuery = 0.0
    private var quitting = false
    var takeFocus: (() -> Void)?
    var closePanel: (() -> Void)?
    var onTransition: ((Phase) -> Void)?
    @Published private var route = Route()
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var status = "正在查找上屏卡"
    @Published private(set) var detail = "启动时不占用设备。"
    @Published private(set) var connected = false
    @Published private(set) var hasPermission = false
    @Published private(set) var measuredFPS: Double = 0
    @Published private(set) var desktopFPS: Double = 0
    @Published private(set) var fps: Double = 24
    @Published private(set) var hiDPI = false
    @Published private(set) var keepDesktop = false
    @Published private(set) var lowLatency = true
    @Published private(set) var bufferDepth = 0
    @Published private(set) var timing = false
    @Published private(set) var signal: VideoSignal?
    private var missingReports = 0
    var signalTitle: String {
        if let signal { return signal.label }
        if phase == .running || phase == .starting { return L10n.text("核验中") }
        return L10n.text("未输出")
    }
    // Per-playback counters from the driver and the output scheduler.
    // Reading on demand avoids a UI update for every completed video frame.
    var playbackReport: String? {
        guard phase == .running else { return nil }
        let startup = fbPrerollDropped()
        let total = String(fbDropped())
        let drops = startup == 0 ? total : L10n.text("%@（其中启动 %@）", total, String(startup))
        return L10n.text("本次输出 · 迟到 %@ · 丢帧 %@ · 跳过 %@", String(fbLate()), drops, String(fbSkipped()))
    }

    var rateHelp: String {
        OutputPresentation.rateHelp(testing: isTesting, desktopFPS: desktopFPS, report: playbackReport,
                                    depth: bufferDepth, latency: latency)
    }

    private var presentation: OutputPresentation {
        OutputPresentation(route: route, phase: phase, requested: requestedInput, live: mirrorID)
    }

    var selectedMirrorID: CGDirectDisplayID { presentation.selectedMirror }
    var waitingMirror: String? {
        guard presentation.waitingForMirror else { return nil }
        return L10n.text("等待镜像 · %@", requestedName ?? L10n.text("所选显示器"))
    }
    var statusSummary: String {
        [waitingMirror, L10n.status(status)].compactMap { $0 }.joined(separator: " · ")
    }

    func cancelWaitingMirror() {
        guard !quitting, presentation.waitingForMirror else { return }
        // Cancel without opening Resolve or activating any other source.
        rememberInput(0)
        route.mode = .resolve
        resolveRequested = false
        failureText = nil
        reconcile()
    }

    @Published private(set) var clockError: String?
    var canTime: Bool {
        phase == .running && activeFeed == .desktop && mirrorID == 0 && selectedMirrorID == 0 &&
            color.display.map { FBDesktopIsExtended($0.displayID) } == true
    }
    var mode: Mode { route.mode }
    var automaticSource: Mode { route.resolveRunning || route.launching ? .resolve : .desktop }
    var isTesting: Bool { route.testing }
    var device: String { connected ? "UltraStudio Monitor 3G" : "" }
    private var rate: Int32 { fps == 59.94 ? 5994 : Int32(fps) }
    private var time: Double { ProcessInfo.processInfo.systemUptime }
    private var resolve: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.resolveID).first { !$0.isTerminated }
    }

    init(defaults: UserDefaults = .standard) {
        source = DesktopSource(color: DisplayColor(defaults: defaults))
        let stored = defaults.double(forKey:"outputFPS")
        if [24,30,50,59.94,60].contains(stored) { fps = stored }
        hiDPI = defaults.bool(forKey: "extensionHiDPI")
        keepDesktop = defaults.bool(forKey: "keepDesktop")
        source.keepDesktop = keepDesktop
        lowLatency = defaults.object(forKey: "lowLatency") as? Bool ?? true
        fbSetLowLatency(lowLatency)
        route.resolveRunning = resolve != nil
        source.onInput = { [weak self] id in
            guard let self, self.activeFeed == .desktop else { return }
            if id != 0 { self.stopClock() }
            self.mirrorID = id
            self.rememberInput(id)
            if self.phase == .running { self.describeInput() }
        }
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .debounce(for: .milliseconds(120), scheduler: RunLoop.main).sink { [weak self] _ in
                let screens = MirrorTarget.screens
                if self?.outputs != screens { self?.outputs = screens }
            }.store(in: &subscriptions)
        let workspace = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.willLaunchApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification
        ]
        for name in names {
            workspace.publisher(for: name).receive(on: RunLoop.main).sink { [weak self] note in
                self?.changed(note)
            }.store(in:&subscriptions)
        }
        monitoring = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for:.milliseconds(800))
                guard let self, !Task.isCancelled else { return }
                await self.tick()
            }
        }
        refresh()
    }

    private func changed(_ note: Notification) {
        guard !quitting else { return }
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        let isResolve = app?.bundleIdentifier == Self.resolveID
        let old = route
        switch note.name {
        case NSWorkspace.willLaunchApplicationNotification where isResolve:
            route.yieldForLaunch(at: time)
        case NSWorkspace.didLaunchApplicationNotification where isResolve,
             NSWorkspace.didActivateApplicationNotification where isResolve:
            route.finishLaunch(running: true)
        case NSWorkspace.didTerminateApplicationNotification where isResolve:
            route.finishLaunch(running: false)
        case NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification:
            route.sleeping = true
            route.testing = false
        case NSWorkspace.sessionDidBecomeActiveNotification, NSWorkspace.didWakeNotification:
            route.sleeping = false
            route.resolveRunning = resolve != nil
        default: return
        }
        if route.feed == .off { rememberInput(0); stopClock() }
        if route.feed != old.feed || route.mode != old.mode || route.launching != old.launching ||
            route.sleeping != old.sleeping { reconcile() }
    }

    private func describeInput() {
        let label = outputs.first(where: { $0.id == mirrorID })?.name ?? "所选显示器"
        let extended = color.display?.hiDPIActive == true ? "扩展屏 · HiDPI" : "扩展屏输出中"
        show(.running, mirrorID == 0 ? extended : "镜像 · " + label,
             "返回达芬奇前，请先点上方「达芬奇」释放设备。")
    }

    private func rememberInput(_ id: CGDirectDisplayID) {
        requestedName = id == 0 ? nil : outputs.first(where: { $0.id == id })?.name
        requestedUUID = id == 0 ? nil : CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
        requestedInput = id
    }

    func toggleClock() {
        if timing { stopClock(); return }
        guard canTime, let screen = color.display else { return }
        clockError = nil
        do {
            try clock.start(displayID: screen.displayID) { [weak self] in
                self?.timing = false
                self?.resumeClock = false
            }
            timing = true
        } catch {
            clock.stop()
            clockError = error.localizedDescription
        }
    }

    private func stopClock(resume: Bool = false) {
        resumeClock = resume && (timing || resumeClock)
        if timing { clock.stop(); timing = false }
        clockError = nil
    }

    func setKeepDesktop(_ enabled: Bool) {
        guard !quitting, enabled != keepDesktop else { return }
        keepDesktop = enabled
        color.defaults.set(enabled, forKey: "keepDesktop")
        source.keepDesktop = enabled
        if !enabled { Task { await source.discardParked() } }
    }

    func setLowLatency(_ enabled: Bool) {
        guard !quitting, enabled != lowLatency else { return }
        lowLatency = enabled
        color.defaults.set(enabled, forKey: "lowLatency")
        fbSetLowLatency(enabled)
    }

    func setHiDPI(_ enabled: Bool) {
        guard !quitting, hiDPI != enabled, selectedMirrorID == 0 else { return }
        hiDPI = enabled
        color.defaults.set(enabled, forKey: "extensionHiDPI")
        if route.feed == .desktop { refresh() }
    }

    func mirror(_ target: MirrorTarget) {
        // Revalidate the original UUID, including if the menu stayed open
        // during a hot plug. Avoid rebuilding NSScreen labels on click.
        guard outputs.contains(target), target.available else { return }
        choose(.desktop, input: target.id)
    }

    func select(_ mode: Mode) {
        // An explicit click always offers a way out of saved Quartz mirroring.
        choose(mode, input: mode == .desktop ? 0 : nil)
    }

    private func choose(_ mode: Mode, input: CGDirectDisplayID?) {
        guard !quitting else { return }
        let next = input ?? 0
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { source.reserveAnimation() }
        if mode != .resolve, activeFeed == .desktop, phase == .running {
            guard source.configureMirror(next) else {
                show(.running, "切换失败，保留当前画面", "所选显示器不可用，请在系统设置中检查连接。")
                return
            }
            if next == mirrorID { describeInput() }
            else {
                show(.running, next == 0 ? "正在连接扩展屏" : "正在连接镜像", "等待视频输出设备就绪。")
            }
        }
        if next != 0 || mode == .resolve { stopClock() }
        rememberInput(next)
        route.testing = false
        route.mode = mode
        failureText = nil
        resolveRequested = mode == .resolve && resolve != nil
        if mode == .desktop && resolve?.isActive == true { takeFocus?(); NSApp.activate() }
        if mode == .auto { route.resolveRunning = resolve != nil }
        reconcile()
    }

    func setAutomatic(_ enabled: Bool) {
        guard !quitting, enabled != (mode == .auto) else { return }
        if enabled {
            select(.auto)
        } else {
            // Leave the current source unchanged when unchecking this preference.
            // A manual click on the Resolve button is the action that brings it forward.
            resolveRequested = false
            route.mode = automaticSource
            reconcile()
        }
    }

    func setFPS(_ value: Double) {
        guard !quitting, [24,30,50,59.94,60].contains(value), fps != value else { return }
        fps = value
        color.defaults.set(value, forKey:"outputFPS")
        refresh()
    }

    func toggleTest() {
        guard !quitting else { return }
        route.testing.toggle()
        resolveRequested = false
        if route.testing && resolve?.isActive == true { takeFocus?(); NSApp.activate() }
        refresh()
    }

    func requestPermission() {
        hasPermission = DesktopSource.askPermission()
        if !hasPermission {
            open("x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        }
        refresh()
    }

    func openDisplays() { open("x-apple.systempreferences:com.apple.Displays-Settings.extension") }
    private func open(_ string: String) {
        if let url = URL(string:string) { NSWorkspace.shared.open(url) }
    }

    func refresh() {
        guard !quitting else { return }
        failureText = nil
        reconcile()
    }

    private func show(_ phase: Phase, _ title: String, _ subtitle: String) {
        let changed = self.phase != phase || status != title
        self.phase = phase
        status = title
        detail = subtitle
        let waiting = waitingMirror
        if changed || waiting != lastPendingName {
            lastPendingName = waiting
            onTransition?(phase)
        }
    }

    // A replacement waits until its predecessor has completely unwound. A slow
    // capture permission response can never start playback after a later stop.
    private func reconcile() {
        epoch += 1
        let ticket = epoch
        let previous = pending
        previous?.cancel()
        pending = Task { [weak self] in
            await previous?.value
            guard let self, self.epoch == ticket else { return }
            await self.apply(ticket)
            if self.epoch == ticket { self.pending = nil }
        }
    }

    private func stop(resumeTest: Bool = false) async {
        stopClock(resume: resumeTest)
        signal = nil
        missingReports = 0
        let keep = keepDesktop && !route.sleeping && !quitting && failureText == nil
        guard activeFeed != .off else {
            if !keep { await source.discardParked() }
            return
        }
        show(.stopping,"正在释放上屏卡","正在移除映桥扩展屏。")
        activeFeed = .off
        measuredFPS = 0
        desktopFPS = 0
        latency = 0
        latencyCount = 0
        latencyTotal = 0
        bufferDepth = 0
        mirrorID = 0
        let hr = await card.release()
        if resolveRequested && route.mode == .resolve && !quitting && hr == 0 {
            resolveRequested = false
            closePanel?()
            _ = resolve?.activate(options: [])
        }
        await source.stop(keepScreen: keep && hr == 0)
        if hr != 0 { resolveRequested = false; failureText = "设备停止时返回 \(hex(hr))，请刷新状态。" }
    }

    private func problem(_ text: String) {
        stopClock()
        rememberInput(0)
        failureText = text
        route.testing = false
        reconcile()
    }

    private func apply(_ ticket: Int) async {
        let target = route.feed
        let outputRate = rate
        if route.sleeping || activeFeed != target || activeRate != outputRate ||
            (target == .desktop && activeHiDPI != hiDPI) || failureText != nil || quitting {
            await stop(resumeTest: target == .desktop && requestedInput == 0 && !quitting && failureText == nil)
        }
        guard ticket == epoch, !quitting else { return }
        if resolveRequested && target == .off && failureText == nil {
            resolveRequested = false
            closePanel?()
            _ = resolve?.activate(options: [])
        }
        if let failureText {
            show(.error,"输出已停止",failureText)
            return
        }
        if activeFeed != .off { return }
        hasPermission = DesktopSource.authorized
        if target == .off {
            let state = await card.inspect(outputRate)
            guard ticket == epoch else { return }
            idle(state)
            return
        }
        if route.mode == .auto, !route.testing, resolve != nil {
            route.resolveRunning = true
            let state = await card.inspect(rate)
            guard ticket == epoch else { return }
            idle(state)
            return
        }
        if target == .desktop && !hasPermission {
            let state = await card.inspect(rate)
            guard ticket == epoch else { return }
            connected = state.result != FBNoDriver && state.result != FBMissing
            guard state.result == FBSuccess else { unavailable(state); return }
            show(.permission,"需要屏幕录制权限","只采集映桥扩展屏或所选的镜像来源。授权后如未生效，请重新打开映桥。")
            return
        }
        show(.starting, target == .desktop ? (requestedInput == 0 ? "正在连接扩展屏" : "正在连接镜像") : "正在打开测试图","等待视频输出设备就绪。")
        if route.mode == .auto { try? await Task.sleep(for:.milliseconds(450)) }
        guard ticket == epoch else { return }
        if resolve?.isActive == true {
            if target == .bars { route.testing = false }
            show(.busy,"达芬奇仍在前台","请切换到其他应用，等待达芬奇释放视频输出。")
            return
        }
        do {
            if target == .desktop {
                // Reconfiguring WindowServer can stall the DeckLink worker for
                // several frames. Do not start playback until the display and capture stream
                // are ready. Inspect first so a busy card never creates a desktop.
                let state = await card.inspect(outputRate)
                guard ticket == epoch else { return }
                guard state.result == FBSuccess else { unavailable(state); return }
                // The card query and automatic handoff can suspend. Revalidate
                // the exact display immediately before creating the stream.
                if requestedInput != 0 {
                    guard let requestedUUID, CGDisplayGetDisplayIDFromUUID(requestedUUID) == requestedInput,
                          CGDisplayIsOnline(requestedInput) != 0 else {
                        rememberInput(0)
                        show(.error,"镜像来源已断开","请重新选择要镜像的屏幕，或点「扩展屏」启用独立桌面。")
                        return
                    }
                }
                try await source.start(fps: outputRate == 5994 ? 60_000/1_001 : fps, mirror: requestedInput,
                    hiDPI: hiDPI,
                    beforeOutput: { try await self.startOutput(target, outputRate, ticket, firstImage: $0) },
                    onFrame: { fbPushTimed($0, $1, $2) }, onError: { [weak self] message in
                        Task { @MainActor in
                            guard let self, self.activeFeed == .desktop else {return}
                            self.problem(message)
                        }
                    })
            } else {
                try await startOutput(target, outputRate, ticket)
            }
        } catch {
            await stop()
            guard ticket == epoch else { return }
            if target == .bars { route.testing = false }
            switch error {
            case StartFailure.card(let state): unavailable(state)
            case StartFailure.resolve:
                show(.busy,"达芬奇仍在前台","请切换到其他应用，等待达芬奇释放视频输出。")
            default: show(.error,"画面未启动",error.localizedDescription)
            }
            return
        }
        guard ticket == epoch else { await stop(); return }
        lastProgress = time
        sampleTime = time
        sampleFrames = fbCount()
        sampleUpdates = fbUpdated()
        if target == .bars {
            show(.running, "正在输出测试图","彩条底部的青色短条会持续移动。关闭测试图可返回所选模式。")
        } else {
            describeInput()
            if resumeClock {
                resumeClock = false
                if !timing { toggleClock() }
            }
        }
    }

    private enum StartFailure: Error {
        case card(FBState)
        case resolve
    }

    private func startOutput(_ target: Feed, _ outputRate: Int32, _ ticket: Int,
                             firstImage: FirstImage? = nil) async throws {
        precondition((target == .bars) == (firstImage == nil))
        // Resolve may have launched while the desktop was being attached.
        for attempt in 0...1 {
            guard ticket == epoch, !quitting, !Task.isCancelled else { throw CancellationError() }
            guard resolve?.isActive != true, !(mode == .auto && target == .desktop && resolve != nil)
            else { throw StartFailure.resolve }
            let state = try await card.start(outputRate, firstImage: firstImage)
            if state.result == FBBusy && attempt == 0 {
                try await Task.sleep(for: .milliseconds(360))
                continue
            }
            guard state.result == FBSuccess else { throw StartFailure.card(state) }
            activeFeed = target
            activeRate = outputRate
            activeHiDPI = hiDPI
            connected = true
            // Mark the card active before unwinding, so stop() releases it.
            guard ticket == epoch else { throw CancellationError() }
            updateSignal(state)
            return
        }
    }

    private func idle(_ s: FBState) {
        connected = s.result != FBNoDriver && s.result != FBMissing
        guard connected else { unavailable(s); return }
        if route.sleeping { show(.idle,"已暂停","会话恢复后重新检查设备。") }
        else if route.launching { show(.idle,"正在让出上屏卡","等待达芬奇完成设备识别。") }
        else if s.result == FBBusy { show(.idle,"上屏卡已由其他应用使用","映桥未占用输出。") }
        else if mode == .auto && route.resolveRunning { show(.idle,"已为达芬奇留出上屏卡","达芬奇退出后将恢复扩展屏。") }
        else { show(.idle,"上屏卡已释放","达芬奇可使用此设备。映桥不会自动打开项目。") }
    }

    private func unavailable(_ s: FBState) {
        connected = s.result != FBNoDriver && s.result != FBMissing
        switch s.result {
        case FBNoDriver: show(.offline,"未找到 Desktop Video","请安装 Blackmagic Desktop Video 驱动并重新打开映桥。")
        case FBMissing: show(.offline,"未检测到上屏卡","请检查 UltraStudio Monitor 3G 的连接。")
        case FBBusy: show(.busy,"其他应用正在输出","映桥不会抢占设备。请先释放输出，或在达芬奇中启用空闲时停止输出。")
        case FBUnsupported: show(.error,"设备不支持此格式","请尝试切换至 24 fps。")
        case FBSignalMismatch: show(.error,"逐行输出未确认",signalFailure(s, rate))
        default: show(.error,"无法启用输出","Desktop Video 返回 \(hex(s.code))。")
        }
    }

    private func updateSignal(_ s: FBState) {
        let next = VideoSignal(requested: activeRate, actual: s.actualRate, progressive: s.progressive,
                               psf: s.psf, levelA: s.levelA, verified: s.verified, clockVerified: s.clockVerified)
        if signal != next { signal = next }
        missingReports = next == nil ? missingReports + 1 : 0
    }

    private func signalFailure(_ s: FBState, _ requested: Int32) -> String {
        let target = requested == 5994 ? "1080p59.94" : "1080p\(requested)"
        let status: String
        switch s.mode {
        case 0x48693530: status = "驱动返回 1080i50。"
        case 0x48693539: status = "驱动返回 1080i59.94。"
        case 0x48693630: status = "驱动返回 1080i60。"
        default:
            if s.psf { status = "上屏卡仍在使用 PsF。" }
            else if requested > 30 && !s.levelA { status = "未能确认高帧率输出。" }
            else { status = "驱动没有确认 \(target)。" }
        }
        return status + "请检查 Desktop Video 设置，或改选较低帧率。"
    }

    private func tick() async {
        guard pending == nil, !quitting, !route.sleeping else { return }
        if route.launching {
            let app = resolve
            var next = route
            let ended = next.pollLaunch(at: time, running: app != nil, finished: app?.isFinishedLaunching == true)
            if next != route { route = next }
            if ended { reconcile(); return }
        }
        if route.mode == .auto && !route.launching && route.resolveRunning != (resolve != nil) {
            route.resolveRunning = resolve != nil
            reconcile()
            return
        }
        if activeFeed != .off {
            let ticket = epoch
            let readback = await card.readOutput()
            guard ticket == epoch, activeFeed != .off, !quitting else { return }
            updateSignal(readback)
            if missingReports >= 3 {
                problem(signalFailure(readback, activeRate))
                return
            }
            let count = fbCount()
            let now = time
            if count > sampleFrames { lastProgress = now }
            if fbFailure() != 0 || now - lastProgress > 2.5 {
                problem("未收到硬件的完成回调，请检查连接后刷新。")
                return
            }
            if now - sampleTime >= 1.5 {
                measuredFPS = Double(count - sampleFrames)/(now - sampleTime)
                let updates = fbUpdated()
                desktopFPS = Double(updates - sampleUpdates)/(now - sampleTime)
                sampleUpdates = updates
                let snapshot = fbLatency()
                bufferDepth = Int(snapshot.depth)
                // A reset would discard the frames still in flight across this boundary.
                let total = snapshot.meanMs * Double(snapshot.count)
                if snapshot.count > latencyCount {
                    latency = max(0, (total - latencyTotal) / Double(snapshot.count - latencyCount))
                } else {
                    latency = snapshot.count == latencyCount ? 0 : snapshot.meanMs
                }
                latencyCount = snapshot.count
                latencyTotal = total
                sampleFrames = count
                sampleTime = now
            }
            return
        }
        guard time - lastQuery >= 1.4 else { return }
        lastQuery = time
        if phase == .busy && resolve?.isActive == true { return }
        if phase == .permission {
            if DesktopSource.authorized { refresh() }
            return
        }
        guard phase != .error else { return }
        let ticket = epoch
        let state = await card.inspect(rate)
        guard ticket == epoch else { return }
        if route.feed == .off { idle(state) }
        else if state.result == FBSuccess { reconcile() }
        else { unavailable(state) }
    }

    private func hex(_ n:UInt32) -> String { String(format:"0x%08X",n) }
    func finish() async {
        quitting = true
        monitoring?.cancel()
        subscriptions.removeAll()
        epoch += 1
        pending?.cancel()
        await pending?.value
        await stop()
        await source.stop()
    }
}
