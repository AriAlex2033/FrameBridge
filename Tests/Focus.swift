import AppKit
let w = NSWorkspace.shared
if let target = CommandLine.arguments.dropFirst().first,
   let app = NSRunningApplication.runningApplications(withBundleIdentifier: target).first {
    print("activate", target, app.activate(options: []))
    RunLoop.main.run(until: .now.addingTimeInterval(1.0))
}
print("front", w.frontmostApplication?.bundleIdentifier ?? "unknown")
