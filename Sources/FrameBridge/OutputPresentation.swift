import Foundation

/// The running display is confirmed by capture. While the card is unavailable,
/// the user must still see which source will be used when it becomes available.
struct OutputPresentation {
    let route: Route
    let phase: Phase
    let requested: UInt32
    let live: UInt32

    var waitingForMirror: Bool {
        route.feed == .desktop && requested != 0 && (phase != .running || requested != live)
    }

    var selectedMirror: UInt32 {
        route.feed == .desktop ? requested : 0
    }

    static func rateHelp(testing: Bool, desktopFPS: Double, report: String?, depth: Int, latency: Double) -> String {
        let updates = String(format: "%.1f", desktopFPS)
        var lines = [testing
            ? L10n.text("上屏卡每秒正常完成的测试图帧数。")
            : L10n.text("上屏卡完成帧率包含重复帧。桌面送入约 %@ 帧/秒，静止时可能更低。", updates)]
        if let report { lines.append(report) }
        if depth > 0 { lines.append(L10n.text("当前输出缓冲 %@ 帧。", String(depth))) }
        if !testing && latency > 0 {
            lines.append(L10n.text("从采集回调到上屏卡回执约 %@ ms，不含监视器。用「双屏延迟测试」测两屏差值。",
                                   String(Int(latency.rounded()))))
        }
        return lines.joined(separator: "\n")
    }
}
