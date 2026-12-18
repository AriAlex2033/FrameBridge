enum Mode: Hashable, CaseIterable { case desktop, resolve, auto }
enum Phase: Equatable { case idle, starting, running, stopping, busy, offline, permission, error }
enum Feed: Equatable { case off, desktop, bars }

/// Driver read-back, never inferred from the rate picker or callback frequency.
/// The monitor does not report its input format back to this device.
struct VideoSignal: Equatable {
    let rate: Int32
    let levelA: Bool
    let clockVerified: Bool

    init?(requested: Int32, actual: Int32, progressive: Bool, psf: Bool, levelA: Bool, verified: Bool,
          clockVerified: Bool = false) {
        guard verified, progressive, !psf, actual == requested,
              [24, 30, 50, 5994, 60].contains(actual),
              actual <= 30 || levelA else { return nil }
        rate = actual
        self.levelA = actual > 30 && levelA
        self.clockVerified = clockVerified
    }

    var name: String { "1080p" + (rate == 5994 ? "59.94" : String(rate)) }
    var label: String { "1080p SDR" }
    var detail: String {
        clockVerified ? L10n.text("逐行配置 %@ · SDR", name) : L10n.text("驱动回读 %@ · SDR", name)
    }
    var note: String {
        clockVerified
            ? L10n.text("硬件时钟匹配，驱动未更新当前制式。请以监视器输入信息为准。")
            : L10n.text("上屏卡已回报逐行制式，接收端以监视器为准。")
    }
}

// Resolve can request playback BEFORE didActivate is delivered. Give auto
// mode a predictable boundary: the whole lifetime of Resolve, including launch.
struct Route: Equatable {
    var mode: Mode = .resolve
    var testing = false
    var resolveRunning = false
    var sleeping = false

    // Workspace can deliver willLaunch without either follow-up notification.
    // Allow the process time to register, then only time out a continuous absence.
    private enum Launch: Equatable { case idle, missing(since: Double), present }
    private var launch = Launch.idle
    private static let absenceGrace = 5.0
    var launching: Bool { launch != .idle }

    var feed: Feed {
        guard !sleeping && !launching else { return .off }
        if testing { return .bars }
        switch mode {
        case .resolve: return .off
        case .desktop: return .desktop
        case .auto: return resolveRunning ? .off : .desktop
        }
    }

    mutating func yieldForLaunch(at time: Double) {
        launch = .missing(since: time)
        resolveRunning = true
        returnToResolve()
    }

    mutating func finishLaunch(running: Bool) {
        launch = .idle
        resolveRunning = running
        if running { returnToResolve() }
    }

    /// Use the controller's monotonic clock. Return true once when the pending
    /// handoff ends, including in manual modes where the feed can remain off.
    mutating func pollLaunch(at time: Double, running: Bool, finished: Bool) -> Bool {
        guard launching else { return false }
        if running {
            guard finished else {
                launch = .present
                return false
            }
        } else {
            guard case .missing(let since) = launch else {
                launch = .missing(since: time)
                return false
            }
            guard time - since >= Self.absenceGrace else { return false }
        }
        finishLaunch(running: running)
        return true
    }

    mutating func returnToResolve() {
        testing = false
        if mode == .desktop { mode = .resolve }
    }
}
