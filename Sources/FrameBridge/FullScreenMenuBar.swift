import AppKit
import Combine

/// macOS handles the actual top-edge gesture, tracking open menus and hit
/// testing. The setting is shared by all native full-screen Spaces. It is
/// independent of the preference for an ordinary desktop (_HIHideMenuBar).
struct FullScreenMenuBar {
    static let didChange = Notification.Name("AppleInterfaceFullScreenMenuBarVisibilityChangedNotification")
    private static let key = "AppleMenuBarVisibleInFullscreen" as CFString
    private let domain: CFString
    private let notify: () -> Void

    static let system = FullScreenMenuBar(domain: kCFPreferencesAnyApplication) {
        DistributedNotificationCenter.default().postNotificationName(
            didChange, object: nil, userInfo: nil, deliverImmediately: true)
    }

    init(domain: CFString, notify: @escaping () -> Void) {
        self.domain = domain
        self.notify = notify
    }

    var autoHides: Bool {
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let visible = CFPreferencesCopyValue(Self.key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return (visible as? Bool) != true
    }

    // Called only by a user changing the switch. Never infer a system-wide
    // choice from the former per-app "fullScreenViewing" setting.
    func setAutoHide(_ enabled: Bool) -> Bool {
        guard autoHides != enabled else { return true }
        CFPreferencesSetValue(Self.key, (!enabled) as CFBoolean, domain,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        guard CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost),
              autoHides == enabled else { return false }
        notify()
        return true
    }
}

/// Manual recovery for a stuck macOS menu. Only available for the current
/// login session's known, automatically relaunched system service.
@MainActor
final class MenuBarRecovery: ObservableObject {
    @Published private(set) var reloading = false
    private static let identifier = "com.apple.MenuBarAgent"
    private static let executable = "/System/Library/CoreServices/MenuBarAgent.app/Contents/MacOS/MenuBarAgent"

    private let currentPID: () -> pid_t?
    private let requestExit: (pid_t) -> Bool

    init(currentPID: @escaping () -> pid_t?, requestExit: @escaping (pid_t) -> Bool) {
        self.currentPID = currentPID
        self.requestExit = requestExit
    }

    private static let supported: Bool = {
        guard let job = NSDictionary(contentsOfFile: "/System/Library/LaunchAgents/com.apple.MenuBarAgent.plist")
        else { return false }
        return job["Label"] as? String == identifier && job["Program"] as? String == executable &&
            job["KeepAlive"] as? Bool == true
    }()

    static let system = MenuBarRecovery(currentPID: {
        guard supported else { return nil }
        let candidates = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
        guard candidates.count == 1, let app = candidates.first, !app.isTerminated,
              app.isFinishedLaunching, app.executableURL?.path == executable,
              app.processIdentifier > 1 else { return nil }
        let pid = app.processIdentifier
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_uid == getuid(), info.pbi_pid == pid else { return nil }
        return pid
    }, requestExit: { pid in
        kill(pid, SIGTERM) == 0
    })

    var available: Bool { candidate() != nil }

    // The second click must still refer to the service the user saw. Wait
    // for a different, fully launched instance without repeating the signal.
    func candidate() -> pid_t? { reloading ? nil : currentPID() }

    func reload(confirmedPID pid: pid_t) async -> Bool {
        guard pid > 1, !Task.isCancelled, candidate() == pid else { return false }
        reloading = true
        defer { reloading = false }
        guard requestExit(pid) else { return false }
        // launchd can throttle relaunches for ten seconds.
        for _ in 0..<75 {
            do { try await Task.sleep(for: .milliseconds(200)) } catch { return false }
            if let next = currentPID(), next > 1, next != pid { return true }
        }
        return false
    }
}
