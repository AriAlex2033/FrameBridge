import SwiftUI

struct ColorOptions: View {
    @ObservedObject var color: DisplayColor
    @ObservedObject private var language = LanguageSettings.shared
    let ink: Color
    let muted: Color
    let openDisplays: () -> Void
    let finish: () -> Void
    private struct Item: Identifiable, Sendable {
        let id: URL
        let title: String
    }
    @State private var files: [Item] = []

    private var spec: ProfileSpec? { color.choice.components }
    private var current: ProfileSpec { spec ?? ProfileSpec() }
    private var profileName: String {
        let name = color.activeName ?? color.choice.title
        return color.choice == .factory ? L10n.text(name) : name
    }
    private var profileLabel: String {
        if case .custom = color.choice { return L10n.text("映桥自定") }
        return color.choice == .factory ? L10n.text(color.choice.title) : color.choice.title
    }

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 8) {
                row("描述文件", profileLabel) {
                    option(L10n.text("映桥自定"), custom) { color.select(.custom(current)) }
                    option(L10n.text("映桥 · FrameBridge（系统默认）"), color.choice == .factory) { color.select(.factory) }
                    if !files.isEmpty {
                        Divider()
                        ForEach(files) { file in
                            let item = ColorChoice.installed(file.id)
                            option(file.title, color.choice == item) { color.select(item) }
                        }
                    }
                }
                Divider()
                row("色彩空间", spec?.space.rawValue ?? L10n.text("由 ICC 定义")) {
                    ForEach(RGBSpace.allCases, id: \.self) { space in
                        option(space.rawValue, spec?.space == space) { color.select(.custom(ProfileSpec(space))) }
                    }
                }
                row("Gamma", L10n.text(spec?.gamma.label ?? "由 ICC 定义")) {
                    option(L10n.text("匹配色彩空间 · %@", L10n.text(current.space.defaultGamma.label)), false) {
                        changeGamma(current.space.defaultGamma)
                    }
                    Divider()
                    ForEach(Transfer.allCases, id: \.self) { curve in
                        if curve == .sRGB { Divider() }
                        option(L10n.text(curve.label), spec?.gamma == curve) { changeGamma(curve) }
                    }
                }
                .disabled(spec == nil)
                row("白点", spec?.white.rawValue ?? L10n.text("由 ICC 定义")) {
                    ForEach(WhitePoint.allCases, id: \.self) { point in
                        let label = String(format: "%@    x %.5f   y %.5f", point.rawValue, point.xy.0, point.xy.1)
                        option(label, spec?.white == point) {
                            var next = current
                            next.white = point
                            color.select(.custom(next))
                        }
                    }
                }
                .disabled(spec == nil)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let error = color.error {
                    Label(L10n.text(error), systemImage: "exclamationmark.triangle")
                } else if color.applying {
                    Label(L10n.text("正在同步系统描述文件…"), systemImage: "arrow.triangle.2.circlepath")
                } else {
                    Text(profileName).fontWeight(.medium).foregroundStyle(ink)
                    if color.mirrorSpace != nil {
                        Label(L10n.text("仅转换镜像输出，来源屏幕颜色不变"), systemImage: "rectangle.on.rectangle")
                    } else if color.activeName != nil {
                        Label(L10n.text("系统已应用此描述文件"), systemImage: "checkmark.circle.fill")
                    } else {
                        Text(L10n.text("开启扩展屏后同步到系统设置"))
                    }
                }
                if spec == nil {
                    Text(L10n.text("选择色彩空间即可自定 Gamma 和白点。"))
                } else if current.space == .bt2020 {
                    Text(L10n.text("请将监视器设为 BT.2020 NCL · SDR。"))
                } else if ![RGBSpace.rec709, .sRGB].contains(current.space) {
                    Text(L10n.text("请匹配监视器色域，视频矩阵为 BT.709。"))
                }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(L10n.text("恢复 709")) { color.select(.reference) }
                    .help(L10n.text("Rec.709 · Gamma 2.4 · D65"))
                Button(L10n.text("系统设置…"), action: openDisplays)
                Spacer(minLength: 0)
                Button(L10n.text("完成"), action: finish)
                    .buttonStyle(PanelGlassButton(prominent: true))
                    .keyboardShortcut(.defaultAction)
            }
            .font(.system(size: 12, weight: .medium))
            .buttonStyle(PanelGlassButton())
            .lineLimit(1).minimumScaleFactor(0.82)
        }
        .task {
            files = await Task.detached(priority: .utility) {
                ColorChoice.installedProfiles().map { Item(id: $0, title: ColorChoice.installed($0).title) }
            }.value
        }
    }

    private var custom: Bool {
        if case .custom = color.choice { return true }
        return false
    }
    private func changeGamma(_ gamma: Transfer) {
        var next = current
        next.gamma = gamma
        color.select(.custom(next))
    }

    private func option(_ title: String, _ chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if chosen { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }

    private func row<Options: View>(_ key: String, _ value: String,
                                    @ViewBuilder options: () -> Options) -> some View {
        let title = L10n.text(key)
        return HStack(spacing: 6) {
            Text(title).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.9).layoutPriority(1)
            Spacer(minLength: 0)
            Menu(content: options) {
                Text(value).lineLimit(1).minimumScaleFactor(0.9).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(PanelGlassMenuButton(expanded: true))
            .foregroundStyle(ink)
            .fontWeight(.medium)
            .help(value)
            .accessibilityLabel(title)
            .accessibilityValue(value)
        }
        .font(.system(size: 12.5))
    }
}
