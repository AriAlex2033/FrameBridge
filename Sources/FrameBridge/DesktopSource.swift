import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
@preconcurrency import ScreenCaptureKit
import VirtualDesktop

typealias FrameSink = @Sendable (CVPixelBuffer, Bool, Double) -> Void

// Read the latest validated image at each card acquisition attempt, including
// a retry after FBBusy. The reader never crosses between capture sessions.
typealias FirstImage = @Sendable () -> (CVPixelBuffer, Bool)?

@MainActor
final class DesktopSource {
    static var authorized: Bool { CGPreflightScreenCaptureAccess() }
    static func askPermission() -> Bool { authorized || CGRequestScreenCaptureAccess() }

    let color: DisplayColor
    var onInput: ((CGDirectDisplayID) -> Void)?
    private var current: DesktopRun?
    private let pool = DesktopPool()
    var hasParkedScreen: Bool { pool.hasParkedScreen }
    func canResume(fps: Double, hiDPI: Bool) -> Bool { pool.canResume(fps: fps, hiDPI: hiDPI) }
    var keepDesktop: Bool {
        get { pool.enabled }
        set { pool.enabled = newValue }
    }
    func reserveAnimation() { pool.allowAnimation() }
    func discardParked() async { await pool.discard() }
    init(color: DisplayColor? = nil) { self.color = color ?? DisplayColor() }

    func configureMirror(_ id: CGDirectDisplayID) -> Bool {
        guard let run = current, let selection = MirrorSelection(id) else { return false }
        if run.isCapturing(selection) { return true }
        // Never run a Quartz transaction from a button or menu handler.
        // The monitor serializes switches and the latest request wins.
        run.request(selection)
        return true
    }

    func start(fps: Double, mirror: CGDirectDisplayID? = nil, hiDPI: Bool = false, resuming: Bool = false,
               beforeOutput: @MainActor (@escaping FirstImage) async throws -> Void = { _ in },
               onFrame: @escaping FrameSink,
               onError: @escaping @Sendable (String) -> Void) async throws {
        guard fps.isFinite, (1...120).contains(fps) else { throw CaptureFailure("输出刷新率无效。") }
        guard Self.authorized else {
            throw CaptureFailure("请在系统设置的「录屏与系统录音」中允许映桥录制屏幕。")
        }
        try Task.checkCancellation()
        // An omitted source always means a new, independent desktop. Take
        // the UUID snapshot before WindowServer can recycle a display ID.
        guard let selection = MirrorSelection(mirror ?? 0) else {
            throw CaptureFailure("所选镜像来源不可用，请重新选择。")
        }
        let previous = current
        let run = DesktopRun(color: color, pool: pool, fps: fps, hiDPI: hiDPI)
        run.resumeOnly = resuming
        run.request(selection)
        current = run
        await previous?.close()
        do {
            try check(run)
            // WindowServer and SCStream can both stall other video callbacks
            // during startup. Wait for a validated image before acquiring the card.
            try await reconnect(run, fps, onFrame, holdFrames: true)
            try check(run)
            guard let output = run.output, output.valid else {
                throw CaptureFailure("等待视频输出期间显示器发生变化，请重新连接。")
            }
            try await beforeOutput { output.firstImage() }
            try check(run)
            guard output.valid else {
                throw CaptureFailure("等待视频输出期间显示器发生变化，请重新连接。")
            }
            output.beginDelivery()
            onInput?(output.mirrorID)
            run.monitor = Task { [weak self, weak run] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                    guard let self, let run, self.current === run else { return }
                    do {
                        if let desktop = run.screen {
                            await run.arrangement.observe(desktop)
                            if desktop.ready, run.output?.valid == true,
                               try self.color.checkProfile(on: desktop) == nil { continue }
                        }
                        if run.output?.valid != true || run.shouldRetryStream || run.revision != self.color.revision {
                            try await self.reconnect(run, fps, onFrame)
                        }
                    } catch {
                        guard !Task.isCancelled, self.current === run else { return }
                        // Keep cleanup reachable by a concurrent quit or restart.
                        // The monitor must not wait on its own task.
                        run.monitor = nil
                        await run.close()
                        guard self.current === run else { return }
                        self.current = nil
                        onError(error.localizedDescription)
                        return
                    }
                }
            }
        } catch {
            guard current === run else { throw CancellationError() }
            current = nil
            // Returning to Resolve mid-start must not destroy the desktop
            // that was just borrowed from the pool.
            await run.close(keepScreen: resuming)
            throw error
        }
    }

    private func waitForScreen(_ screen: FBVirtualDesktop, in run: DesktopRun,
                               hiDPI: Bool) async throws {
        var stable = false
        for _ in 0..<60 {
            try check(run)
            if await run.prepare(screen) {
                // A cached mirror transaction can arrive after the display
                // first goes online. Wait for two consecutive matches.
                if !stable {
                    stable = true
                    try await Task.sleep(for: .milliseconds(90))
                    continue
                }
                // Changing the origin of a mirror sink silently unmirrors it.
                await run.arrangement.didAttach(screen)
                await run.arrangement.observe(screen, force: true)
                return
            }
            stable = false
            try await Task.sleep(for: .milliseconds(80))
        }
        if hiDPI, FBDesktopIsExtended(screen.displayID), !screen.hiDPIActive {
            throw CaptureFailure("macOS 未启用 960 × 540 的 2 倍 HiDPI。请关闭 HiDPI 后重试。")
        }
        throw CaptureFailure("映桥显示器尚未就绪，请检查所选显示器是否仍在线。")
    }

    // Drain the old stream before releasing its screen. Keep the card clock
    // alive across changes. A mirror requires only the selected source UUID.
    private func prepareRoute(_ run: DesktopRun) async throws -> CaptureRoute? {
        if let direct = run.direct {
            guard direct.available else { throw CaptureFailure("镜像来源已断开") }
            await run.detach(keep: true)
            try check(run)
            guard run.direct == direct else { return nil }
            if color.mirrorSpace == nil { try color.beginMirror() }
            guard let space = color.mirrorSpace else { return nil }
            return CaptureRoute(mirroring: direct, to: space)
        }
        color.endMirror()
        if run.screen == nil {
            try await run.attach()
            try check(run)
            guard let screen = run.screen else { return nil }
            try await waitForScreen(screen, in: run, hiDPI: run.hiDPI)
            try check(run)
            try await color.attach(screen)
        }
        guard let screen = run.screen, await run.prepare(screen), run.direct == nil,
              try color.checkProfile(on: screen) != nil else { return nil }
        return CaptureRoute(screen.displayID)
    }

    private func reconnect(_ run: DesktopRun, _ fps: Double, _ onFrame: @escaping FrameSink,
                           holdFrames: Bool = false) async throws {
        var until = ProcessInfo.processInfo.systemUptime + 5
        var lastRequest = run.requestNumber
        var failure = "未收到画面，请检查显示器连接和屏幕录制权限。"
        var retryByBounds = run.output?.sourceMismatch == true
        await run.endCapture()
        while ProcessInfo.processInfo.systemUptime < until {
            try check(run)
            let request = run.requestNumber
            if request != lastRequest {
                lastRequest = request
                retryByBounds = false
                until = ProcessInfo.processInfo.systemUptime + 5
            }
            guard let route = try await prepareRoute(run), request == run.requestNumber else {
                try await Task.sleep(for: .milliseconds(85))
                continue
            }
            let revision = color.revision
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                try check(run)
                // SCDisplay entries can outlive the corresponding Quartz
                // screen. Never substitute another display on a stale list.
                guard request == run.requestNumber, route.current,
                      let display = content.displays.first(where: { $0.displayID == route.input }),
                      display.frame.size == route.size else {
                    try await Task.sleep(for: .milliseconds(80))
                    continue
                }
                // CIContext and the pixel buffer pool can be expensive on first use.
                let bt2020 = color.choice.uses2020
                let output = try await Task.detached(priority: .userInitiated) {
                    try DesktopOutput(route: route, bt2020: bt2020, holdFrames: holdFrames, onFrame: onFrame)
                }.value
                try check(run)
                guard request == run.requestNumber, revision == color.revision, route.current else { continue }
                run.output = output
                if retryByBounds, !route.mirrored || run.direct != nil {
                    let region = try RegionCapture(route: route, output: output)
                    run.region = region
                    if !route.mirrored { run.regionDisplays = DesktopRun.onlineIDs() }
                    region.start(fps: fps)
                } else {
                    // Capture the composited desktop exactly as WindowServer hit-tests
                    // it. Excluding a title or menu window hides only its pixels.
                    let filter = SCContentFilter(display: display, excludingWindows: [])
                    // Keep the real menu and title bar in sync with native hit testing.
                    filter.includeMenuBar = true
                    let config = Self.configuration(fps: fps, route: route)
                    let stream = SCStream(filter: filter, configuration: config, delegate: output)
                    try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: output.queue)
                    try await stream.startCapture()
                    guard current === run, !Task.isCancelled else {
                        try? await stream.stopCapture()
                        throw CancellationError()
                    }
                    run.stream = stream
                }
                for _ in 0..<55 {
                    try check(run)
                    if !output.valid || request != run.requestNumber || revision != color.revision ||
                        ProcessInfo.processInfo.systemUptime >= until { break }
                    if output.receivedFrame && request == run.requestNumber && revision == color.revision {
                        run.revision = revision
                        run.didConnect()
                        if !holdFrames { onInput?(output.mirrorID) }
                        return
                    }
                    try await Task.sleep(for: .milliseconds(25))
                }
                if let message = output.failure { failure = message }
                if output.sourceMismatch { retryByBounds = true }
            } catch {
                try check(run)
                failure = error.localizedDescription
            }
            await run.endCapture()
            try await Task.sleep(for: .milliseconds(80))
        }
        throw CaptureFailure(run.screen?.ready == false ? "映桥显示器或所选镜像来源已断开。" : failure)
    }

    func stop(keepScreen: Bool = false) async {
        let run = current
        current = nil
        await run?.close(keepScreen: keepScreen)
        if !keepScreen || !pool.enabled { await pool.discard() }
    }

    deinit {
        if let run = current { Task { @MainActor in await run.close() } }
    }

    private func check(_ run: DesktopRun) throws {
        try Task.checkCancellation()
        guard current === run else { throw CancellationError() }
    }

    private static let matte = CGColor(gray: 0, alpha: 1)
    private static func configuration(fps: Double, route: CaptureRoute) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.width = 1920
        config.height = 1080
        // The capture callback, converter and the latest-frame mailbox can
        // each hold a surface. Leave one available for the next display tick.
        config.queueDepth = 4
        // The virtual desktop already runs at the output rate. A second
        // independent throttle here can delay a fresh frame until the next
        // capture tick. Keep the rate cap for arbitrary mirror sources.
        config.minimumFrameInterval = route.mirrored
            ? CMTime(value: Int64((120_000 / fps).rounded()), timescale: 120_000)
            : .zero
        config.showsCursor = true
        config.captureDynamicRange = .SDR
        config.scalesToFit = true
        config.preservesAspectRatio = true
        config.backgroundColor = matte
        config.destinationRect = route.destination
        // Do not force sRGB. Quartz applies the target ICC for an extended
        // desktop, while a mirrored input is converted by MirrorFrames.
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.capturesAudio = false
        config.captureMicrophone = false
        return config
    }
}

struct CaptureFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}

// Serialize blocking WindowServer operations outside the main actor. The
// controller always awaits teardown before requesting a replacement.
private actor DisplayWorker {
    func create(fps: Double, hiDPI: Bool, preserveFormat: Bool) throws -> FBVirtualDesktop {
        try autoreleasepool {
            try FBVirtualDesktop(refreshRate: fps, hiDPI: hiDPI, preserveExternalFormat: preserveFormat)
        }
    }

    func prepare(_ screen: FBVirtualDesktop, independent: Bool) -> Bool {
        let id = screen.displayID
        guard FBDesktopIsOwned(id) else { return false }
        let master = CGDisplayMirrorsDisplay(id)
        if (master != 0 && (independent || MirrorSelection.isPhone(master))) ||
            (master == 0 && CGDisplayIsInMirrorSet(id) != 0) {
            // Clear only a restored or unsafe system pairing of our own sink.
            _ = screen.configureMirror(0)
            return false
        }
        return screen.ready && (master != 0 || screen.ensureDesktopScale())
    }

    func remove(_ screen: FBVirtualDesktop) {
        if CGDisplayMirrorsDisplay(screen.displayID) != 0 { _ = screen.configureMirror(0) }
        screen.invalidate()
    }
}

// A parked extension has no capture stream and owns no DeckLink resources.
// Only keep it by explicit preference. Never create one for a mirror.
@MainActor private final class DesktopPool {
    let worker = DisplayWorker()
    var enabled = false
    private var resumeAt = ContinuousClock.now

    // AppKit may synchronously wait for WindowServer while rebuilding its
    // NSScreen list, even when the transaction itself ran on a worker.
    // Let the visible part of the spring finish before an unavoidable
    // add/remove. Preparation, card release and direct mirrors never wait.
    func allowAnimation() {
        resumeAt = .now + .milliseconds(350)
    }

    private func waitForAnimation() async {
        if resumeAt > .now { try? await Task.sleep(until: resumeAt, clock: .continuous) }
    }

    private var parked: (screen: FBVirtualDesktop, fps: Double, hiDPI: Bool)?
    var hasParkedScreen: Bool { parked != nil }
    func canResume(fps: Double, hiDPI: Bool) -> Bool {
        guard enabled, let saved = parked, saved.fps == fps, saved.hiDPI == hiDPI else { return false }
        return FBDesktopIsExtended(saved.screen.displayID)
    }

    func acquire(fps: Double, hiDPI: Bool, arrangement: Arrangement, resumeOnly: Bool = false) async throws -> FBVirtualDesktop {
        if canResume(fps: fps, hiDPI: hiDPI), let saved = parked {
            parked = nil
            return saved.screen
        }
        // Automatic restoration may never create a replacement display.
        if resumeOnly { throw CaptureFailure("映桥显示器尚未就绪，请检查所选显示器是否仍在线。") }
        if let saved = parked {
            parked = nil
            await worker.remove(saved.screen)
        }
        await waitForAnimation()
        try Task.checkCancellation()
        let preserve = await arrangement.willAttach()
        try Task.checkCancellation()
        return try await worker.create(fps: fps, hiDPI: hiDPI, preserveFormat: preserve)
    }

    func release(_ screen: FBVirtualDesktop, fps: Double, hiDPI: Bool, keep: Bool) async {
        if keep, enabled, parked == nil, FBDesktopIsExtended(screen.displayID) {
            parked = (screen, fps, hiDPI)
        } else {
            await waitForAnimation()
            await worker.remove(screen)
        }
    }

    func discard() async {
        guard let saved = parked else { return }
        parked = nil
        await worker.remove(saved.screen)
    }
}

@MainActor
private final class DesktopRun {
    let color: DisplayColor
    let arrangement: Arrangement
    let pool: DesktopPool
    let fps: Double
    let hiDPI: Bool
    init(color: DisplayColor, pool: DesktopPool, fps: Double, hiDPI: Bool) {
        self.pool = pool
        self.fps = fps
        self.hiDPI = hiDPI
        self.color = color
        self.arrangement = Arrangement(defaults: color.defaults)
    }
    var revision = -1
    var resumeOnly = false
    var screen: FBVirtualDesktop?
    var output: DesktopOutput?
    var stream: SCStream?
    var region: RegionCapture?
    // Retry direct capture once when a competing virtual display disconnects.
    // Never infer a source from this set. The new stream passes the usual checks.
    var regionDisplays: Set<CGDirectDisplayID>?
    static func onlineIDs() -> Set<CGDirectDisplayID>? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(32, &displays, &count) == .success,
              count > 0, count < 32 else { return nil }
        return Set(displays.prefix(Int(count)))
    }
    var shouldRetryStream: Bool {
        guard let regionDisplays, let current = Self.onlineIDs() else { return false }
        return !regionDisplays.isSubset(of: current)
    }
    var monitor: Task<Void, Never>?
    private var cleanup: Task<Void, Never>?
    private(set) var requestNumber = 0
    private(set) var direct: MirrorSelection?
    private var pending: MirrorSelection?

    func isCapturing(_ selection: MirrorSelection) -> Bool {
        guard let output, output.route.sink == (screen?.displayID ?? 0),
              !shouldRetryStream, !color.applying, revision == color.revision else { return false }
        return output.route.selected.canReuse(for: selection, pending: pending,
                                              receivedFrame: output.receivedFrame, valid: output.valid)
    }

    func request(_ selection: MirrorSelection) {
        requestNumber += 1
        pending = selection
        direct = selection.needsDesktop ? nil : selection
        // In software mirror mode the Quartz configuration does not change,
        // so a target change must explicitly invalidate the old output.
        output?.disable()
    }

    func didConnect() { pending = nil }

    func attach() async throws {
        if resumeOnly {
            screen = try await pool.acquire(fps: fps, hiDPI: hiDPI, arrangement: arrangement, resumeOnly: true)
            resumeOnly = false
            return
        }
        do { screen = try await pool.acquire(fps: fps, hiDPI: hiDPI, arrangement: arrangement) }
        catch {
            try await Task.sleep(for: .milliseconds(500))
            screen = try await pool.acquire(fps: fps, hiDPI: hiDPI, arrangement: arrangement)
        }
    }

    func prepare(_ screen: FBVirtualDesktop) async -> Bool {
        await pool.worker.prepare(screen, independent: pending != nil)
    }

    func detach(keep: Bool) async {
        guard let screen else { return }
        await arrangement.observe(screen, force: true)
        color.detach(screen)
        self.screen = nil
        await pool.release(screen, fps: fps, hiDPI: hiDPI, keep: keep)
    }

    func endCapture() async {
        let pending = output
        pending?.disable()
        region?.stop()
        region = nil
        regionDisplays = nil
        output = nil
        let capture = stream
        stream = nil
        if let pending {
            await withCheckedContinuation { continuation in
                pending.queue.async { continuation.resume() }
            }
        }
        if let capture { try? await capture.stopCapture() }
    }

    // Ask ScreenCaptureKit to stop while its display is still online. Removing
    // the display first can leave the stream waiting on a gone WindowServer source.
    func close(keepScreen: Bool = false) async {
        if let cleanup { await cleanup.value; return }
        let watching = monitor
        watching?.cancel()
        monitor = nil
        output?.disable()
        let cleanup = Task { @MainActor in
            // An in-flight allocation must finish before detaching its result.
            await watching?.value
            await self.endCapture()
            self.color.endMirror()
            await self.detach(keep: keepScreen)
        }
        self.cleanup = cleanup
        await cleanup.value
    }
}

private final class DesktopOutput: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "FrameBridge.desktop", qos: .userInteractive)
    let route: CaptureRoute
    private let mirror: MirrorFrames?
    private let bt2020: Bool
    private let onFrame: FrameSink
    private let lock = NSLock()
    private var enabled = true
    private var delivered = false
    private var mismatched = false
    private var problem: String?
    var sourceMismatch: Bool { lock.withLock { mismatched } }
    var failure: String? { lock.withLock { problem } }
    var receivedFrame: Bool { lock.withLock { delivered } }
    var valid: Bool { lock.withLock { enabled } && route.current }

    var mirrorID: CGDirectDisplayID { route.mirrored ? route.input : 0 }

    // Accessed only on queue after initialization. Keep the newest valid frame
    // during activation so that an idle desktop also supplies a first image.
    private var holding: Bool
    private var pending: (CVPixelBuffer, Double)?

    init(route: CaptureRoute, bt2020: Bool, holdFrames: Bool, onFrame: @escaping FrameSink) throws {
        holding = holdFrames
        self.route = route
        self.bt2020 = bt2020
        self.onFrame = onFrame
        mirror = route.mirrored ? try MirrorFrames(route: route) : nil
    }

    func disable() { lock.withLock { enabled = false } }
    func fail(_ message: String, wrongSource: Bool = false) {
        lock.withLock {
            if enabled {
                mismatched = wrongSource
                problem = message
            }
            enabled = false
        }
    }

    // On macOS 27 the SCContentFilter can list the correct display ID
    // while the stream returns a different virtual display, scaled to the
    // requested dimensions. Check provenance *before* passing any pixels on.
    private func matchesInput(_ info: NSDictionary, _ image: CVPixelBuffer) -> Bool {
        guard let raw = info[SCStreamFrameInfo.screenRect] as? NSDictionary,
              let x = raw["X"] as? NSNumber, let y = raw["Y"] as? NSNumber,
              let w = raw["Width"] as? NSNumber, let h = raw["Height"] as? NSNumber else { return false }
        let bounds = CGDisplayBounds(route.input)
        // Metadata may contain sub-point rounding when letterboxing a
        // Retina screen. Require all four edges to match to half a point.
        guard abs(x.doubleValue - bounds.minX) < 0.5, abs(y.doubleValue - bounds.minY) < 0.5,
              abs(x.doubleValue + w.doubleValue - bounds.maxX) < 0.5,
              abs(y.doubleValue + h.doubleValue - bounds.maxY) < 0.5 else { return false }
        // A mirror may be tone-mapped into a different working space and
        // then converted by MirrorFrames. An independent desktop is already
        // encoded in the exact profile verified by DisplayColor.
        if route.mirrored { return true }
        guard let tag = CVBufferCopyAttachment(image, kCVImageBufferCGColorSpaceKey, nil),
              CFGetTypeID(tag) == CGColorSpace.typeID else { return false }
        if CFEqual(route.outputSpace, tag) { return true }
        guard let expected = route.outputSpace.copyICCData(),
              let actual = (tag as! CGColorSpace).copyICCData() else { return false }
        return CFEqual(expected, actual)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        fail("屏幕采集已停止。\(error.localizedDescription)")
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        // SCStream presentation timestamps can refer to a future display time.
        // Use the actual callback entry for an unbiased local pipeline interval.
        let received = CMClockGetTime(CMClockGetHostTimeClock()).seconds
        guard type == .screen, sample.isValid, sample.dataReadiness == .ready,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false),
              let first = (attachments as NSArray).firstObject as? NSDictionary,
              let value = first[SCStreamFrameInfo.status] as? Int,
              let status = SCFrameStatus(rawValue: value) else { return }
        switch status {
        case .idle: return
        case .blank, .suspended, .stopped:
            fail("扩展屏画面已中断。")
            return
        case .complete, .started: break
        @unknown default: return
        }
        // A valid sample may be marked decode-only. An explicitly empty
        // capture region has no image to present either. In both cases keep
        // the last completed output frame, including a real black scene.
        guard first[kCMSampleAttachmentKey_DoNotDisplay] as? Bool != true,
              let image = sample.imageBuffer else { return }
        if let rect = first[SCStreamFrameInfo.contentRect] as? NSDictionary,
           let content = CGRect(dictionaryRepresentation: rect as CFDictionary),
           content.isEmpty { return }
        guard CVPixelBufferGetWidth(image) == 1920, CVPixelBufferGetHeight(image) == 1080,
              CVPixelBufferGetPixelFormatType(image) == kCVPixelFormatType_32BGRA else {
            fail("扩展屏未提供 1920 × 1080 的 BGRA 画面。")
            return
        }
        guard valid else { return }
        guard matchesInput(first, image) else {
            fail("系统返回了另一块屏幕的画面，映桥已阻止输出。", wrongSource: true)
            return
        }
        let frame: CVPixelBuffer
        if let mirror {
            guard let converted = mirror.converted(image), valid else { return }
            frame = converted
        } else { frame = image }
        deliver(frame, received)
    }

    // Card calls this on its own actor. Keep conversion and card I/O off the
    // capture queue. The strong reference keeps this buffer out of its pool.
    func firstImage() -> (CVPixelBuffer, Bool)? {
        queue.sync {
            guard holding, let (image, _) = pending, valid else { return nil }
            return (image, bt2020)
        }
    }

    func beginDelivery() {
        queue.async { [weak self] in
            guard let self else { return }
            holding = false
            defer { pending = nil }
            if let (frame, time) = pending, valid { onFrame(frame, bt2020, time) }
        }
    }

    func deliver(_ frame: CVPixelBuffer, _ received: Double) {
        guard valid else { return }
        if holding { pending = (frame, received) }
        else { onFrame(frame, bt2020, received) }
        lock.withLock { delivered = true }
    }
}

/// macOS can route two distinct virtual display IDs to the first virtual
/// screen's stream. Its global-rectangle API uses the compositor coordinates
/// instead. Only use it for our own independent desktop or an explicitly
/// selected, uniquely identifiable, independent mirror source.
private final class RegionCapture: @unchecked Sendable {
    private let route: CaptureRoute
    private let output: DesktopOutput
    private let pool: CVPixelBufferPool
    private let timer: DispatchSourceTimer
    private let cap = [kCVPixelBufferPoolAllocationThresholdKey as String: 5] as CFDictionary
    // Only touched on the serial output queue.
    private var sequence: UInt64 = 0
    private var displayed: UInt64 = 0
    private var waiting = 0
    private var lastSuccess = ProcessInfo.processInfo.systemUptime

    init(route: CaptureRoute, output: DesktopOutput) throws {
        self.route = route
        self.output = output
        let options: [String: Any] = [
            kCVPixelBufferWidthKey as String: 1920, kCVPixelBufferHeightKey as String: 1080,
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        var result: CVPixelBufferPool?
        guard CVPixelBufferPoolCreate(nil, nil, options as CFDictionary, &result) == kCVReturnSuccess,
              let result else { throw CaptureFailure("无法建立独立屏采集缓冲。") }
        pool = result
        timer = DispatchSource.makeTimerSource(queue: output.queue)
    }

    func start(fps: Double) {
        timer.setEventHandler { [weak self] in self?.next() }
        timer.schedule(deadline: .now(), repeating: 1 / fps, leeway: .milliseconds(1))
        timer.resume()
    }

    func stop() { timer.cancel() }

    private func owns(_ rect: CGRect) -> Bool {
        guard output.valid, !rect.isEmpty, rect.size == route.size,
              CGDisplayBounds(route.input) == rect, CGDisplayIsInMirrorSet(route.input) == 0,
              (route.sink == 0 || FBDesktopIsExtended(route.sink)) else { return false }
        var displays = [CGDirectDisplayID](repeating: 0, count: 2)
        var count: UInt32 = 0
        return CGGetDisplaysWithRect(rect.insetBy(dx: 0.5, dy: 0.5), 2, &displays, &count) == .success
            && count == 1 && displays[0] == route.input
    }

    private func next() {
        guard output.valid else { timer.cancel(); return }
        if ProcessInfo.processInfo.systemUptime - lastSuccess > 1.5 {
            output.fail("映桥扩展屏采集超时，正在重新连接。")
            timer.cancel()
            return
        }
        guard waiting < 3 else { return }
        let rect = CGDisplayBounds(route.input)
        guard owns(rect) else { return }
        let config = SCScreenshotConfiguration()
        config.dynamicRange = .sdr
        config.displayIntent = .local
        config.showsCursor = true
        config.width = Int(route.destination.width)
        config.height = Int(route.destination.height)
        // No fileURL. The image stays in memory and is released after delivery.
        sequence &+= 1
        let ticket = sequence
        waiting += 1
        SCScreenshotManager.captureScreenshot(rect: rect, configuration: config) { [weak self] shot, _ in
            let received = CMClockGetTime(CMClockGetHostTimeClock()).seconds
            let image = shot?.sdrImage
            self?.output.queue.async { [weak self] in
                guard let self else { return }
                self.waiting -= 1
                guard ticket > self.displayed, let image, self.owns(rect) else { return }
                self.publish(image, from: rect, ticket: ticket, at: received)
            }
        }
    }

    private func publish(_ image: CGImage, from rect: CGRect, ticket: UInt64, at received: Double) {
        var frame: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(nil, pool, cap, &frame) == kCVReturnSuccess,
              let frame, CVPixelBufferLockBaseAddress(frame, []) == kCVReturnSuccess else { return }
        let rendered: Bool = autoreleasepool {
            defer { CVPixelBufferUnlockBaseAddress(frame, []) }
            let flags = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            guard let base = CVPixelBufferGetBaseAddress(frame), let context = CGContext(
                data: base, width: 1920, height: 1080, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(frame), space: route.outputSpace, bitmapInfo: flags
            ) else { return false }
            if route.mirrored {
                context.setFillColor(gray: 0, alpha: 1)
                context.fill(CGRect(x: 0, y: 0, width: 1920, height: 1080))
            }
            context.setBlendMode(.copy)
            context.draw(image, in: route.destination)
            return true
        }
        guard rendered, owns(rect) else { return }
        CVBufferSetAttachment(frame, kCVImageBufferCGColorSpaceKey, route.outputSpace, .shouldPropagate)
        lastSuccess = ProcessInfo.processInfo.systemUptime
        displayed = ticket
        output.deliver(frame, received)
    }
}
