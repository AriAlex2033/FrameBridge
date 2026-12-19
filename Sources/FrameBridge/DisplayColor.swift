import Combine
import ColorSync
import Foundation
import CoreGraphics
import VirtualDesktop

enum ColorChoice: Equatable, Codable {
    case custom(ProfileSpec)
    case installed(URL)
    case factory

    static let reference = ColorChoice.custom(ProfileSpec())
    static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/ColorSync/Profiles/FrameBridge", isDirectory: true)
    private static let knownSystemProfiles: [String: ProfileSpec] = [
        "DCI(P3) RGB.icc": ProfileSpec(.dciP3), "Display P3.icc": ProfileSpec(.displayP3),
        "sRGB Profile.icc": ProfileSpec(.sRGB), "ITU-2020.icc": ProfileSpec(.bt2020),
        // The system ITU profiles render with the HDTV display curve on this OS.
        // Leave its rendering to ColorSync, distinct from an explicit inverse OETF.
        "ITU-709.icc": ProfileSpec(.rec709)
    ]

    var components: ProfileSpec? {
        switch self {
        case .custom(let preset): return preset
        case .installed(let url) where url.deletingLastPathComponent().path == "/System/Library/ColorSync/Profiles":
            return Self.knownSystemProfiles[url.lastPathComponent]
        default: return nil
        }
    }
    var title: String {
        switch self {
        case .custom(let preset): return preset.name
        case .factory: return "映桥 · FrameBridge"
        case .installed(let url): return FBProfileName(url) ?? url.deletingPathExtension().lastPathComponent
        }
    }
    var summary: String {
        switch self {
        case .custom(let p):
            return p.gamma == .sRGB || p.gamma == .rec709 || p.gamma == .bt2020
                ? p.space.rawValue : "\(p.space.rawValue) · \(p.gamma.rawValue)"
        case .factory: return "系统默认"
        case .installed: return "系统 ICC"
        }
    }
    var uses2020: Bool {
        if let p = components { return p.space == .bt2020 }
        guard case .installed(let url) = self, let data = try? Data(contentsOf: url),
              let cs = CGColorSpace(iccData: data as CFData) else { return false }
        return cs.name == CGColorSpace.itur_2020
    }

    static func fromSystem(_ url: URL, factory: URL?) -> Self {
        if url.path == factory?.path { return .factory }
        if url.deletingLastPathComponent().path == directory.path,
           let spec = ProfileSpec(filename: url.lastPathComponent),
           (try? Data(contentsOf: url)) == spec.icc() { return .custom(spec) }
        return .installed(url)
    }

    func file() throws -> URL? {
        switch self {
        case .factory: return nil
        case .installed(let url):
            guard url.isFileURL, Self.isRGBProfile(url) else { throw ColorFailure("该 RGB 描述文件已不可用，请重新选择。") }
            return url
        case .custom(let preset):
            let url = Self.directory.appendingPathComponent(preset.filename)
            let data = preset.icc()
            guard CGColorSpace(iccData: data as CFData)?.model == .rgb else {
                throw ColorFailure("macOS 未能解析生成的色彩描述文件。")
            }
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            if (try? Data(contentsOf: url)) != data { try data.write(to: url, options: .atomic) }
            return url
        }
    }

    private static func isRGBProfile(_ url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count >= 132,
              data[16..<20] == Data("RGB ".utf8), data[12..<16] == Data("mntr".utf8) ||
              data[12..<16] == Data("spac".utf8) else { return false }
        return CGColorSpace(iccData: data as CFData)?.model == .rgb
    }

    static func installedProfiles() -> [URL] {
        // Include profiles registered outside the three standard folders (e.g.
        // the Adobe video profiles also offered by macOS Displays settings).
        let root = directory.path + "/"
        var seen = Set<Data>()
        let profiles: [(URL, String)] = Set(FBInstalledProfiles()).compactMap { url in
            guard !url.path.hasPrefix(root), isRGBProfile(url),
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe),
                  seen.insert(data).inserted, let name = FBProfileName(url) else { return nil }
            return (url, name)
        }
        return profiles.sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }.map { $0.0 }
    }
}

struct ColorFailure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

@MainActor final class DisplayColor: ObservableObject {
    private static let key = "displayColor.v1"
    let defaults: UserDefaults
    @Published private(set) var choice: ColorChoice
    @Published private(set) var activeName: String?
    @Published private(set) var error: String?
    @Published private(set) var applying = false
    private(set) weak var display: FBVirtualDesktop?
    private var requested: URL?
    private var publishChange = false
    private var announcement: Task<Void, Never>?
    private var deadline: TimeInterval = 0
    private(set) var verified: URL?
    private(set) var revision = 0
    private var activeSpace: CGColorSpace?
    private var lastCheck = 0.0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        choice = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ColorChoice.self, from: $0) } ?? .reference
    }

    private func save(_ next: ColorChoice) {
        if choice != next { choice = next }
        defaults.set(try? JSONEncoder().encode(next), forKey: Self.key)
    }

    // Direct mirrors have no ColorSync display of their own. Convert the
    // output pixels to the selected ICC, never assign it to the source Mac.
    @Published private(set) var mirrorSpace: CGColorSpace?

    private func outputSpace(_ next: ColorChoice) throws -> CGColorSpace {
        if let url = try next.file() {
            guard let space = CGColorSpace(iccData: try Data(contentsOf: url) as CFData),
                  space.model == .rgb else { throw ColorFailure("该 RGB 描述文件已不可用，请重新选择。") }
            return space
        }
        // The virtual display factory profile uses Rec.709 primaries and sRGB TRC.
        return CGColorSpace(name: CGColorSpace.sRGB)!
    }

    func beginMirror() throws {
        mirrorSpace = try outputSpace(choice)
        error = nil
        revision &+= 1
    }

    func endMirror() { if mirrorSpace != nil { mirrorSpace = nil } }

    func select(_ next: ColorChoice) {
        error = nil
        do {
            if let display { try request(next, on: display) }
            else if mirrorSpace != nil {
                mirrorSpace = try outputSpace(next)
                revision &+= 1
            }
            save(next)
        } catch { self.error = error.localizedDescription }
    }

    private func request(_ next: ColorChoice, on screen: FBVirtualDesktop) throws {
        let file = try next.file()
        guard screen.ready, let target = file ?? screen.factoryProfileURL else {
            throw ColorFailure("映桥正在切换显示器，稍后请重试。")
        }
        let changed = screen.profileURL?.path != target.path || !FBProfileIsActive(screen.displayID, target)
        guard !changed || screen.assignProfile(file) else {
            throw ColorFailure("无法为映桥扩展屏切换描述文件，请重试。")
        }
        publishChange = changed || publishChange
        deadline = ProcessInfo.processInfo.systemUptime + 2.5
        requested = target
        applying = true
    }

    func attach(_ screen: FBVirtualDesktop) async throws {
        display = screen
        error = nil
        for _ in 0..<40 {
            try Task.checkCancellation()
            guard screen === display else { throw CancellationError() }
            if screen.factoryProfileURL != nil { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        try request(choice, on: screen)
        while true {
            try Task.checkCancellation()
            guard screen === display else { throw CancellationError() }
            if try checkProfile(on: screen) != nil { return }
            try await Task.sleep(for: .milliseconds(45))
        }
    }

    // ColorSync's preference and the compositor can update at different times.
    // Never report success until both the URL and the live ICC bytes agree.
    func checkProfile(on screen: FBVirtualDesktop) throws -> URL? {
        guard display === screen else { throw CancellationError() }
        let now = ProcessInfo.processInfo.systemUptime
        guard FBDesktopIsOwned(screen.displayID) else { return nil }
        let currentSpace = CGDisplayCopyColorSpace(screen.displayID)
        if !applying, let activeSpace, CFEqual(currentSpace, activeSpace),
           now - lastCheck < 0.65 { return verified }
        lastCheck = now
        guard let url = screen.profileURL else {
            if !applying { applying = true; deadline = now + 2.5 }
            if now > deadline { throw ColorFailure("无法读取映桥的色彩描述文件。") }
            return nil
        }
        if let requested, url.path != requested.path, now < deadline { return nil }
        if !applying && url.path == verified?.path, let activeSpace, CFEqual(currentSpace, activeSpace) {
            return verified
        }
        if !applying { deadline = now + 2.5; applying = true }
        guard FBProfileIsActive(screen.displayID, url), let name = FBActiveProfileName(screen.displayID) else {
            if now > deadline { throw ColorFailure("系统尚未应用所选色彩描述文件。请重试或恢复 Rec.709。") }
            return nil
        }
        let overridden = requested != nil && requested?.path != url.path
        if requested == nil || overridden { save(.fromSystem(url, factory: screen.factoryProfileURL)) }
        if verified?.path != url.path || activeSpace.map({ !CFEqual(currentSpace, $0) }) != false {
            revision &+= 1
        }
        if publishChange && !overridden {
            // ColorSync updates WindowServer, but on some macOS versions an
            // open Displays pane receives no distributed profile change event.
            // Announce our own verified assignment, never echo external changes.
            announce(url, on: screen)
        }
        publishChange = false
        requested = nil
        verified = url
        activeSpace = currentSpace
        activeName = name
        applying = false
        error = overridden ? "系统另选了描述文件，现已跟随系统。" : nil
        return url
    }

    private func announce(_ target: URL, on screen: FBVirtualDesktop) {
        announcement?.cancel()
        announcement = Task { @MainActor [weak screen, weak self] in
            let registered = await Task.detached(priority: .utility) {
                FBInstalledProfiles().contains { $0.path == target.path }
            }.value
            // A just-created file may still be entering the ColorSync cache.
            for delay in (registered ? [150] : [180, 560]) {
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                guard let screen, self?.display === screen, screen.profileURL?.path == target.path,
                      FBProfileIsActive(screen.displayID, target) else { return }
                let name = kColorSyncDisplayDeviceProfilesNotification.takeUnretainedValue() as String
                DistributedNotificationCenter.default().postNotificationName(
                    Notification.Name(name), object: nil, userInfo: nil, deliverImmediately: true)
            }
        }
    }

    func detach(_ screen: FBVirtualDesktop?) {
        guard let screen, display === screen else { return }
        announcement?.cancel()
        announcement = nil
        publishChange = false
        display = nil
        activeName = nil
        verified = nil
        activeSpace = nil
        lastCheck = 0
        requested = nil
        applying = false
    }
}
