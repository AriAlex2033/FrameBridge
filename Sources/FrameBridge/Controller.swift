import AppKit
import Combine
import Hardware
import VirtualDesktop

// Serialize SDK entry points without ever doing synchronous playback on the UI thread.
private actor Card {
    func inspect(_ rate: Int32) -> FBState { fbInspect(rate) }
    func readOutput() -> FBState { fbReadOutput() }
    func start(_ rate: Int32, firstImage: FirstImage?) throws -> FBState {
        try Task.checkCancellation()
        guard let firstImage else { return fbStart(rate, true) }
        guard let (frame, bt2020) = firstImage() else {
            throw CaptureFailure("等待视频输出期间显示器发生变化，请重新连接。")
        }
        try Task.checkCancellation()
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
    private var releasing: Task<UInt32, Never>?
    private var epoch = 0
    private var panelRevision = 0
    private var desktopReturn = DesktopReturn.off
    private var returnCheck: Task<Void, Never>?
    private var handoff: DesktopHandoff?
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
    var requestForeground: (() -> Void)?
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
    @Published private(set) var fps: Double
    @Published private(set) var hiDPI: Bool
    @Published private(set) var keepDesktop: Bool
    @Published private(set) var lowLatency: Bool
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
    var waitingForExtension: Bool {
        phase == .busy && requestedInput == 0 && route.mode == .desktop && route.feed == .desktop
    }
    var statusSummary: String {
        [waitingMirror, L10n.status(status)].compactMap { $0 }.joined(separator: " · ")
    }

    func cancelWaitingOutput() {
        guard !quitting, presentation.waitingForMirror || waitingForExtension else { return }
        // Cancel without opening Resolve or activating any other source.
        rememberInput(0)
        route.mode = .resolve
        cancelDesktopReturn()
        failureText = nil
        reconcile()
    }

    @Published private(set) var clockError: String?
    private var runningExtension: Bool {
        phase == .running && activeFeed == .desktop && mirrorID == 0 && requestedInput == 0
    }
    var canTime: Bool { runningExtension && color.display.map { FBDesktopIsExtended($0.displayID) } == true }
    var mode: Mode { route.mode }
    var automaticSource: Mode { route.resolveRunning || route.launching ? .resolve : .desktop }
    var isTesting: Bool { route.testing }
    var device: String { connected ? "UltraStudio Monitor 3G" : "" }
    private var rate: Int32 { fps == 59.94 ? 5994 : Int32(fps) }
    private var captureFPS: Double { rate == 5994 ? 60_000/1_001 : fps }
    private var time: Double { ProcessInfo.processInfo.systemUptime }
    private var resolve: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.resolveID).first { !$0.isTerminated }
    }

    init(defaults: UserDefaults = .standard) {
        source = DesktopSource(color: DisplayColor(defaults: defaults))
        let preferences = OutputPreferences(defaults)
        fps = preferences.fps
        hiDPI = preferences.hiDPI
        keepDesktop = preferences.keepDesktop
        lowLatency = preferences.lowLatency
        source.keepDesktop = keepDesktop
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
            NSWorkspace.didDeactivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification,
            NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification
        ]
        // The frontmost process can change before didActivate is delivered.
        // Do not defer device handoff to the default run-loop mode (e.g.
        // until an AppKit menu has finished tracking).
        NSWorkspace.shared.publisher(for: \.frontmostApplication, options: [.new])
            .compactMap { $0 }.filter { $0.bundleIdentifier == Self.resolveID }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] editor in
                guard let self, self.frontPID == editor.processIdentifier else { return }
                self.changed(NSWorkspace.didActivateApplicationNotification, app: editor)
            }.store(in: &subscriptions)
        for name in names {
            workspace.publisher(for: name).receive(on: DispatchQueue.main).sink { [weak self] note in
                self?.changed(note.name, app: note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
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

    /// Opening either menu supersedes a click still waiting on hardware.
    func panelRequested() { panelRevision += 1 }

    private func cancelDesktopReturn() {
        returnCheck?.cancel()
        returnCheck = nil
        desktopReturn = .off
    }

    private func visiting(_ editor: NSRunningApplication, foreground: Bool) {
        // Resolve can request the card immediately. Release it before
        // publishing UI changes, checking Quartz, or draining capture.
        beginRelease()
        returnCheck?.cancel()
        returnCheck = nil
        desktopReturn.yield(to: editor.processIdentifier,
                            keeping: keepDesktop && mode != .auto && !route.testing && !route.sleeping,
                            liveExtension: mode == .desktop && runningExtension, foreground: foreground)
    }

    private var frontPID: pid_t? { NSWorkspace.shared.frontmostApplication?.processIdentifier }

    // Some Space switches deliver only a deactivation, others only a new
    // foreground app. Coalesce them and use tick() as a fallback. Leave the
    // device alone while Resolve or another application is still using it.
    private func checkDesktopReturn(departing: Bool = false) {
        guard desktopReturn != .off, returnCheck == nil, pending == nil, !quitting,
              keepDesktop, mode == .resolve, !route.sleeping, !route.launching, !route.testing,
              failureText == nil, activeFeed == .off else { return }
        if !departing {
            let editor = resolve
            guard desktopReturn.canReturn(editor: editor?.processIdentifier, front: frontPID),
                  editor?.isActive != true else { return }
        }
        let ticket = epoch
        returnCheck = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
            guard let self, !Task.isCancelled else { return }
            defer { if !Task.isCancelled { self.returnCheck = nil } }
            let editor = resolve
            guard ticket == epoch, mode == .resolve, !quitting, keepDesktop, editor?.isActive != true,
                  desktopReturn.canReturn(editor: editor?.processIdentifier, front: frontPID) else { return }
            let state = await card.inspect(rate)
            guard !Task.isCancelled, ticket == epoch, !quitting, mode == .resolve, keepDesktop else { return }
            let current = resolve
            guard current?.isActive != true,
                  desktopReturn.begin(editor: current?.processIdentifier, front: frontPID,
                                      parked: source.canResume(fps: captureFPS, hiDPI: hiDPI),
                                      verifiedIdle: state.result == FBSuccess && state.known && state.flags == 0)
            else { return }
            // Deliberately skip choose() and its foreground requests.
            route.mode = .desktop
            reconcile()
        }
    }

    private func changed(_ event: Notification.Name, app: NSRunningApplication?) {
        guard !quitting else { return }
        let isResolve = app?.bundleIdentifier == Self.resolveID
        let old = route
        switch event {
        case NSWorkspace.willLaunchApplicationNotification where isResolve:
            if let app { visiting(app, foreground: app.isActive) }
            route.yieldForLaunch(at: time)
        case NSWorkspace.didLaunchApplicationNotification where isResolve:
            if let app { visiting(app, foreground: app.isActive) }
            route.finishLaunch(running: true)
        case NSWorkspace.didActivateApplicationNotification where isResolve:
            guard let app, app.isActive || frontPID == app.processIdentifier else { return }
            // A cold hotplug can restore the previously active window while
            // WindowServer is arranging Spaces. Do not mistake this for an
            // explicit hand-back before the desktop even has its first frame.
            let restoringSpace = phase == .starting && handoff?.editor == app.processIdentifier
            if restoringSpace && activeFeed == .off {
                resumeAttachmentIfNeeded()
            }
            let manualWait = !desktopReturn.restoring && activeFeed == .off && (phase == .busy || restoringSpace)
            if !manualWait { visiting(app, foreground: true) }
            route.resolveActivated(waitingForOutput: manualWait)
        case NSWorkspace.didActivateApplicationNotification:
            if let app, app.isActive, app.processIdentifier != NSRunningApplication.current.processIdentifier {
                // The user has moved on to another application.
                handoff = nil
            }
            checkDesktopReturn()
            return
        case NSWorkspace.didDeactivateApplicationNotification where isResolve:
            if let app { desktopReturn.didLeave(app.processIdentifier) }
            checkDesktopReturn(departing: true)
            return
        case NSWorkspace.activeSpaceDidChangeNotification:
            checkDesktopReturn()
            return
        case NSWorkspace.didTerminateApplicationNotification where isResolve:
            route.finishLaunch(running: false)
        case NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification:
            cancelDesktopReturn()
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
        else { checkDesktopReturn() }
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
        if !enabled {
            let restoring = desktopReturn.restoring
            cancelDesktopReturn()
            if restoring {
                route.mode = .resolve
                reconcile()
            }
            Task { await source.discardParked() }
        }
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
        // A click on the already selected, idle Resolve segment is not a
        // new handoff. In particular it must not bring the editor forward.
        let editor = mode == .resolve && activeFeed != .off ? resolve : nil
        if let editor { visiting(editor, foreground: editor.isActive) }
        else { cancelDesktopReturn() }
        if next != 0 || mode == .resolve { stopClock() }
        rememberInput(next)
        route.testing = false
        route.mode = mode
        failureText = nil
        if mode == .auto { route.resolveRunning = resolve != nil }
        reconcile(activate: editor)
        if mode == .desktop, let editor = resolve, editor.isActive {
            if next == 0 && activeFeed == .off && !source.hasParkedScreen {
                handoff = DesktopHandoff(editor: editor.processIdentifier)
            }
            requestDesktopFocus(from: editor, ticket: epoch)
        }
    }

    // The menu panel intentionally doesn't activate the app when opened.
    // Only an explicit Extend/Mirror action may ask Resolve to lose focus.
    // AppKit may decline activate() for an accessory in Stage Manager.
    // Retry once through Launch Services if the same editor is still in
    // front. Never chase focus after a cancellation or a switch to another app.
    private func requestDesktopFocus(from editor: NSRunningApplication, ticket: Int) {
        takeFocus?()
        NSApp.activate()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard let self, !self.quitting, self.epoch == ticket,
                  self.route.mode == .desktop, self.route.feed == .desktop,
                  self.phase == .starting || self.phase == .busy,
                  self.handoff?.frameReady != true,
                  !editor.isTerminated, editor.isActive,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == editor.processIdentifier
            else { return }
            self.requestForeground?()
        }
    }

    @discardableResult private func resumeAttachmentIfNeeded() -> pid_t? {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if handoff?.needsActivation(front: front) == true {
            requestForeground?()
        }
        return front
    }

    private func settleAttachment(_ ticket: Int) async throws {
        let deadline = time + 1.25
        while handoff != nil {
            guard ticket == epoch, !quitting, !Task.isCancelled else { throw CancellationError() }
            let front = resumeAttachmentIfNeeded()
            if handoff?.stable(front: front, now: time) == true { return }
            guard time < deadline else { throw StartFailure.resolve }
            try await Task.sleep(for: .milliseconds(40))
        }
    }

    func setAutomatic(_ enabled: Bool) {
        guard !quitting, enabled != (mode == .auto) else { return }
        if enabled {
            select(.auto)
        } else {
            // Leave the current source unchanged when unchecking this preference.
            // A manual click on the Resolve button is the action that brings it forward.
            cancelDesktopReturn()
            route.mode = automaticSource
            reconcile()
        }
    }

    func setFPS(_ value: Double) {
        guard !quitting, OutputPreferences.rates.contains(value), fps != value else { return }
        fps = value
        color.defaults.set(value, forKey:"outputFPS")
        refresh()
    }

    func toggleTest() {
        guard !quitting else { return }
        route.testing.toggle()
        cancelDesktopReturn()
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
    private func reconcile(activate editor: NSRunningApplication? = nil) {
        epoch += 1
        handoff = nil
        returnCheck?.cancel()
        returnCheck = nil
        let ticket = epoch
        let revision = panelRevision
        let origin = editor == nil ? nil : frontPID
        let previous = pending
        previous?.cancel()
        pending = Task { [weak self] in
            await previous?.value
            guard let self, self.epoch == ticket else { return }
            await self.apply(ticket, activate: editor, revision: revision, origin: origin)
            if self.epoch == ticket {
                self.handoff = nil
                self.pending = nil
                self.checkDesktopReturn()
            }
        }
    }

    // Both foreground observations and an explicit click can describe
    // the same visit. Stop the hardware once. Every later start must
    // await this exact task before it can reuse the device.
    private func beginRelease() {
        guard releasing == nil, activeFeed != .off else { return }
        releasing = Task.detached(priority: .userInitiated) { [card] in await card.release() }
    }

    private func stop(resumeTest: Bool = false) async {
        beginRelease()
        stopClock(resume: resumeTest)
        signal = nil
        missingReports = 0
        let keep = keepDesktop && !route.sleeping && !quitting && failureText == nil
        guard let release = releasing else {
            if !keep { await source.discardParked() }
            return
        }
        show(.stopping,"正在释放上屏卡", keep && desktopReturn != .off
             ? "正在保留扩展桌面和窗口。" : "正在停止画面输出。")
        activeFeed = .off
        measuredFPS = 0
        desktopFPS = 0
        latency = 0
        latencyCount = 0
        latencyTotal = 0
        bufferDepth = 0
        mirrorID = 0
        let hr = await release.value
        releasing = nil
        await source.stop(keepScreen: keep && hr == 0)
        if hr != 0 { cancelDesktopReturn(); failureText = "设备停止时返回 \(hex(hr))，请刷新状态。" }
    }

    private func problem(_ text: String) {
        cancelDesktopReturn()
        stopClock()
        rememberInput(0)
        failureText = text
        route.testing = false
        reconcile()
    }

    private func apply(_ ticket: Int, activate editor: NSRunningApplication?, revision: Int, origin: pid_t?) async {
        let target = route.feed
        let outputRate = rate
        if releasing != nil || route.sleeping || activeFeed != target || activeRate != outputRate ||
            (target == .desktop && activeHiDPI != hiDPI) || failureText != nil || quitting {
            await stop(resumeTest: target == .desktop && requestedInput == 0 && !quitting && failureText == nil)
        }
        guard ticket == epoch, !quitting else { return }
        // Activation belongs only to the original explicit Resolve click.
        // Never replay it on refresh, menu presentation, or a focus event.
        if let editor, !editor.isTerminated, target == .off, mode == .resolve,
           failureText == nil, revision == panelRevision, frontPID == origin || editor.isActive {
            closePanel?()
            if !editor.isActive {
                _ = editor.activate(options: [])
            }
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
            cancelDesktopReturn()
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
        if target == .bars && resolve?.isActive == true {
            route.testing = false
            show(.busy,"达芬奇仍在前台","请切换到其他应用，等待达芬奇释放视频输出。")
            return
        }
        do {
            if target == .desktop {
                // Reconfiguring WindowServer can stall the DeckLink worker for
                // several frames. Do not start playback until the display and capture stream
                // are ready. Inspect first so a busy card never creates a desktop.
                try await waitForDesktopOutput(outputRate, ticket)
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
                try await source.start(fps: captureFPS, mirror: requestedInput,
                    hiDPI: hiDPI, resuming: desktopReturn.restoring,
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
            if case .restoring(let id) = desktopReturn {
                // Resolve may return between the idle observation and the
                // first frame. Wait for another hand-back, without activating it.
                if let failure = error as? StartFailure, failure.contended {
                    desktopReturn = .inEditor(id)
                    route.mode = .resolve
                    reconcile()
                    return
                }
                cancelDesktopReturn()
            }
            if target == .bars { route.testing = false }
            switch error {
            case StartFailure.card(let state): unavailable(state)
            case StartFailure.resolve:
                if target == .desktop { waitForDevice() }
                else { show(.busy,"达芬奇仍在前台","请切换到其他应用，等待达芬奇释放视频输出。") }
            default: show(.error,"画面未启动",error.localizedDescription)
            }
            return
        }
        guard ticket == epoch else { await stop(); return }
        cancelDesktopReturn()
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
        var contended: Bool {
            switch self {
            case .resolve: return true
            case .card(let state): return state.result == FBBusy
            }
        }
    }

    // Resolve can be open and have no output, or can be in the background
    // while still driving the hardware. The driver is the authority. Allow
    // a short asynchronous handoff, then let tick() watch for a later release.
    private func waitForDesktopOutput(_ outputRate: Int32, _ ticket: Int) async throws {
        let deadline = time + 1.25
        while true {
            try Task.checkCancellation()
            guard ticket == epoch, !quitting else { throw CancellationError() }
            let state = await card.inspect(outputRate)
            guard ticket == epoch, !quitting else { throw CancellationError() }
            let editor = resolve
            if desktopReturn.restoring, let editor,
               editor.isActive || frontPID == nil || frontPID == editor.processIdentifier {
                throw StartFailure.resolve
            }
            if state.result == FBSuccess {
                guard route.permitsDesktop(resolvePresent: editor != nil, verifiedIdle: state.known && state.flags == 0)
                else { throw StartFailure.resolve }
                return
            }
            guard state.result == FBBusy, editor != nil, mode == .desktop, time < deadline
            else { throw StartFailure.card(state) }
            try await Task.sleep(for: .milliseconds(110))
        }
    }

    private func startOutput(_ target: Feed, _ outputRate: Int32, _ ticket: Int,
                             firstImage: FirstImage? = nil) async throws {
        precondition((target == .bars) == (firstImage == nil))
        guard ticket == epoch, !quitting, !Task.isCancelled else { throw CancellationError() }
        // Resolve may have launched while the desktop was being attached.
        for attempt in 0...1 {
            guard ticket == epoch, !quitting, !Task.isCancelled else { throw CancellationError() }
            if target == .desktop, resolve != nil {
                // A Space can be restored more than once during enumeration
                // and profile attachment. Use the single retry only once the
                // capture stream has delivered its first validated image.
                handoff?.receivedFrame()
                try await settleAttachment(ticket)
                try await waitForDesktopOutput(outputRate, ticket)
            } else if target == .bars && resolve?.isActive == true { throw StartFailure.resolve }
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
            guard ticket == epoch else {
                beginRelease()
                throw CancellationError()
            }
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

    private func waitForDevice() {
        show(.busy, "等待上屏卡释放", "设备空闲后映桥会自动接手。要保持项目打开，请先在达芬奇中开启失焦释放。")
    }

    private func unavailable(_ s: FBState) {
        connected = s.result != FBNoDriver && s.result != FBMissing
        switch s.result {
        case FBNoDriver: show(.offline,"未找到 Desktop Video","请安装 Blackmagic Desktop Video 驱动并重新打开映桥。")
        case FBMissing: show(.offline,"未检测到上屏卡","请检查 UltraStudio Monitor 3G 的连接。")
        case FBBusy where mode == .desktop && route.feed == .desktop && resolve != nil: waitForDevice()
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
        checkDesktopReturn()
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
        let waiting = phase == .busy && route.feed == .desktop
        guard time - lastQuery >= (waiting ? 0.7 : 1.4) else { return }
        lastQuery = time
        if phase == .busy && route.feed != .desktop && resolve?.isActive == true { return }
        if phase == .permission {
            if DesktopSource.authorized { refresh() }
            return
        }
        guard phase != .error else { return }
        let ticket = epoch
        let state = await card.inspect(rate)
        guard ticket == epoch else { return }
        if route.feed == .off { idle(state) }
        else if state.result == FBSuccess {
            if waiting && resolve != nil && (!state.known || state.flags != 0) { return }
            reconcile()
        }
        else { unavailable(state) }
    }

    private func hex(_ n:UInt32) -> String { String(format:"0x%08X",n) }
    func finish() async {
        quitting = true
        cancelDesktopReturn()
        monitoring?.cancel()
        subscriptions.removeAll()
        epoch += 1
        pending?.cancel()
        await pending?.value
        await stop()
        await source.stop()
    }
}
