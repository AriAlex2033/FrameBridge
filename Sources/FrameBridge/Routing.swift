import Foundation

/// Initial choices only. Starting the app must never overwrite a user's saved output.
struct OutputPreferences {
    static let rates: [Double] = [60, 59.94, 50, 30, 24]
    let fps: Double
    let hiDPI: Bool
    let keepDesktop: Bool
    let lowLatency: Bool

    init(_ defaults: UserDefaults) {
        let stored = defaults.double(forKey: "outputFPS")
        fps = Self.rates.contains(stored) ? stored : 60
        hiDPI = defaults.bool(forKey: "extensionHiDPI")
        keepDesktop = defaults.bool(forKey: "keepDesktop")
        lowLatency = defaults.object(forKey: "lowLatency") as? Bool ?? true
    }
}

enum Mode: Hashable, CaseIterable { case desktop, resolve, auto }
enum Phase: Equatable { case idle, starting, running, stopping, busy, offline, permission, error }
enum Feed: Equatable { case off, desktop, bars }

/// A visit to Resolve that began on a live, independent desktop. A parked
/// display alone is not a request to start capture (it may belong to a prior
/// mirror/test session). Revisit the same display only after a real focus edge.
enum DesktopReturn: Equatable {
    case off
    case awaitingEditor(Int32)
    case inEditor(Int32)
    case restoring(Int32)

    var restoring: Bool {
        if case .restoring = self { return true }
        return false
    }

    mutating func yield(to editor: Int32, keeping: Bool, liveExtension: Bool, foreground: Bool) {
        guard keeping, liveExtension || self != .off else { self = .off; return }
        self = foreground ? .inEditor(editor) : .awaitingEditor(editor)
    }

    mutating func didLeave(_ editor: Int32) {
        // A very short visit can already have ended when didActivate runs.
        if self == .awaitingEditor(editor) { self = .inEditor(editor) }
    }

    // nil foreground is common while macOS is switching Spaces. Don't
    // interpret it, or an activation request alone, as leaving Resolve.
    mutating func canReturn(editor: Int32?, front: Int32?) -> Bool {
        guard let front else { return false }
        switch self {
        case .off, .restoring: return false
        case .awaitingEditor(let id), .inEditor(let id):
            if front == id {
                self = .inEditor(id)
                return false
            }
            guard let editor else { return true }  // editor quit
            guard editor == id else { self = .off; return false }
            return self == .inEditor(id)
        }
    }

    mutating func begin(editor: Int32?, front: Int32?, parked: Bool, verifiedIdle: Bool) -> Bool {
        guard parked else { self = .off; return false }
        guard canReturn(editor: editor, front: front), verifiedIdle else { return false }
        // Keep the intent until the first successful frame. An interruption
        // during warm-up must yield just like a running desktop.
        switch self {
        case .awaitingEditor(let id), .inEditor(let id):
            self = .restoring(id)
            return true
        case .off, .restoring: return false
        }
    }
}

/// During a cold attach, macOS can briefly make the old Space active
/// again. Finish the user's click once, only for that original process.
struct DesktopHandoff {
    let editor: Int32
    private(set) var frameReady = false
    private var retried = false
    private var clearSince: Double?

    // Xcode 26 makes the synthesized initializer private with this state.
    init(editor: Int32) {
        self.editor = editor
    }

    mutating func receivedFrame() { frameReady = true }

    mutating func needsActivation(front: Int32?) -> Bool {
        guard frameReady, front == editor else { return false }
        clearSince = nil
        guard !retried else { return false }
        retried = true
        return true
    }

    // Don't start a 60p session in the short idle gap while Resolve is
    // still returning to the foreground and configuring its own 24p link.
    mutating func stable(front: Int32?, now: Double) -> Bool {
        guard frameReady, let front, front != editor else { clearSince = nil; return false }
        guard let clearSince else { self.clearSince = now; return false }
        return now - clearSince >= 0.20
    }
}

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

    // A manual desktop request can wait for the open project to release its
    // output. Bringing Resolve forward while doing that must not cancel it.
    // An actual new launch still yields unconditionally.
    mutating func resolveActivated(waitingForOutput: Bool) {
        if !launching && waitingForOutput && mode == .desktop && !testing {
            resolveRunning = true
        } else {
            finishLaunch(running: true)
        }
    }

    func permitsDesktop(resolvePresent: Bool, verifiedIdle: Bool) -> Bool {
        guard feed == .desktop else { return false }
        if !resolvePresent { return true }
        return mode == .desktop && verifiedIdle
    }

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
