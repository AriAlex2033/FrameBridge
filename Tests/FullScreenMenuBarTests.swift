import Foundation

@main struct FullScreenMenuBarTests {
    @MainActor static func main() async {
        // No real preferences, system broadcasts or process signals in tests.
        let domain = "com.arimac.FrameBridge.MenuBarTests.\(UUID().uuidString)" as CFString
        let visible = "AppleMenuBarVisibleInFullscreen" as CFString
        let desktop = "_HIHideMenuBar" as CFString
        let legacy = "fullScreenViewing" as CFString
        func put(_ key: CFString, _ value: Bool?) {
            CFPreferencesSetValue(key, value.map { $0 as CFBoolean }, domain,
                                  kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            precondition(CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost))
        }
        func get(_ key: CFString) -> Bool? {
            CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? Bool
        }
        defer { for key in [visible, desktop, legacy] { put(key, nil) } }
        var changes = 0
        let settings = FullScreenMenuBar(domain: domain) { changes += 1 }
        for old in [true, false] {
            put(visible, nil)
            put(legacy, old)
            put(desktop, old)
            let before = changes
            precondition(settings.autoHides && settings.setAutoHide(true))
            precondition(get(visible) == nil && changes == before)
            for enabled in [false, true] {
                let n = changes
                precondition(settings.setAutoHide(enabled))
                precondition(settings.autoHides == enabled && get(visible) == !enabled)
                precondition(settings.setAutoHide(enabled) && changes == n + 1)
                precondition(get(desktop) == old && get(legacy) == old)
            }
            put(visible, true)
            precondition(!settings.autoHides && changes == before + 2)
        }

        var current: pid_t?
        var sent = [pid_t]()
        let recovery = MenuBarRecovery(currentPID: { current }, requestExit: { pid in
            sent.append(pid)
            if pid == 101 { return false }
            current = 103
            return true
        })
        precondition(!recovery.available && recovery.candidate() == nil)
        for pid: pid_t in [-1, 0, 1, 100] {
            current = pid == 100 ? 101 : pid
            let result = await recovery.reload(confirmedPID: pid)
            precondition(!result && sent.isEmpty)
        }
        let failed = await recovery.reload(confirmedPID: 101)
        precondition(!failed && sent == [101])
        current = 102
        precondition(recovery.available && recovery.candidate() == 102 && sent == [101])
        let succeeded = await recovery.reload(confirmedPID: 102)
        let repeated = await recovery.reload(confirmedPID: 102)
        precondition(succeeded && !repeated && sent == [101, 102])
        current = 120
        let delayed = MenuBarRecovery(currentPID: { current }, requestExit: { sent.append($0); return true })
        let first = Task { @MainActor in await delayed.reload(confirmedPID: 120) }
        while !delayed.reloading { await Task.yield() }
        precondition(delayed.candidate() == nil && !delayed.available)
        let duplicate = await delayed.reload(confirmedPID: 120)
        current = 121
        let finished = await first.value
        precondition(!duplicate && finished && !delayed.reloading && sent == [101, 102, 120])
        print("Native fullscreen preference and menu bar recovery checks passed")
    }
}
