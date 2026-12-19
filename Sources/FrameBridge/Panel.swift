import SwiftUI

/// The main panel and the status item use the very same surface. Neither its
/// background nor the selected source depends on the key-window appearance.
struct Panel: View {
    static let width: CGFloat = 354
    @ObservedObject private var language = LanguageSettings.shared
    @ObservedObject var presentation: PanelPresentation
    @ObservedObject var controller: Controller
    @ObservedObject var color: DisplayColor
    var close: () -> Void
    let quit: () -> Void
    @State private var showingOptions = false

    init(controller: Controller, presentation: PanelPresentation, close: @escaping () -> Void, quit: @escaping () -> Void) {
        self.presentation = presentation
        self.controller = controller
        self.color = controller.color
        self.close = close
        self.quit = quit
    }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var dark: Bool { scheme == .dark }
    private var ink: Color { dark ? Color(white: 0.97) : Color(white: 0.09) }
    private var muted: Color { dark ? Color(white: 0.80) : Color(white: 0.31) }
    private var surface: Color {
        dark ? Color(red: 0.147, green: 0.153, blue: 0.17) : Color(red: 0.965, green: 0.97, blue: 0.98)
    }
    private var subtitle: String {
        switch presentation.page {
        case .color: return L10n.text("映桥输出 · 1920 × 1080 SDR")
        case .menuBar: return "macOS"
        case .resolveHelp: return "DaVinci Resolve"
        default: return controller.device.isEmpty ? L10n.text("未连接上屏卡") : controller.device
        }
    }
    private var transitioning: Bool { controller.switching }
    private var automatic: Bool { controller.mode == .auto }
    var body: some View {
        VStack(spacing: 12) {
            header
            switch presentation.page {
            case .resolveHelp:
                switchingGuide
                HStack {
                    Spacer()
                    Button(L10n.text("完成")) { presentation.page = .main }
                    .buttonStyle(PanelGlassButton(prominent: true))
                    .keyboardShortcut(.defaultAction).fixedSize()
                }
            case .menuBar:
                MenuBarOptions(muted: muted) { presentation.page = .main }
            case .languages:
                languageChoices
            case .color:
                ColorOptions(color: color, ink: ink, muted: muted, openDisplays: controller.openDisplays,
                             finish: { presentation.page = .main })
            case .main:
                ModeSelector(controller: controller, source: controller.selectedSource, transitioning: transitioning)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                status
                HStack(spacing: 5) {
                    Text(controller.signalTitle)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.88)
                        .foregroundStyle(muted)
                        .accessibilityLabel(controller.signal?.detail ?? controller.signalTitle)
                        .help(controller.signal.map { $0.detail + "\n" + $0.note } ?? L10n.text("输出时显示上屏卡状态。"))
                    Spacer(minLength: 2)
                    Button { presentation.page = .color } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "circle.hexagongrid.fill")
                                .symbolRenderingMode(.multicolor)
                            Text(L10n.text(color.choice.summary)).lineLimit(1).minimumScaleFactor(0.85)
                        }
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    }
                    .buttonStyle(PanelGlassButton())
                    .accessibilityLabel(L10n.text("色彩设置"))
                    .accessibilityValue(L10n.text(color.choice.title))
                    .help(L10n.text(color.choice.title) + " · 1920 × 1080")
                    Spacer(minLength: 2)
                    rateMenu
                }
                if presentation.showTip && !controller.keepDesktop {
                    Divider()
                    firstRunTip
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .frame(width: Self.width)
        .frame(maxHeight: presentation.limit)
        .foregroundStyle(ink)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            // Only this layer defines the outside radius. The window is borderless.
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(surface.opacity(reduceTransparency ? 1 : 0.70))
                .background {
                    if !reduceTransparency {
                        PanelMaterial()
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(dark ? 0.18 : 0.52), lineWidth: 0.7)
                }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().interpolation(.high).frame(width: 34, height: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.text(presentation.page.rawValue)).font(.system(size: 15, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11.5)).foregroundStyle(muted)
                    .lineLimit(1).minimumScaleFactor(0.9)
            }
            Spacer(minLength: 0)
            Button(action: showOptions) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(HeaderGlassButton(trackingMenu: showingOptions))
            .background {
                OptionsAnchor(isPresented: $showingOptions, makeMenu: optionsMenu)
                    .allowsHitTesting(false)
            }
            .accessibilityLabel(L10n.text("更多选项"))
            .accessibilityAction(.showMenu, showOptions)
            .help(L10n.text("设置与测试"))
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
            }
            .accessibilityLabel(L10n.text("关闭面板"))
            .keyboardShortcut(.cancelAction)
            .help(L10n.text("关闭面板，保留菜单栏图标"))
            .buttonStyle(HeaderGlassButton())
        }
    }

    // Both actions acknowledge the tip. Only the dedicated settings command
    // below ever changes the output preference.
    private var firstRunTip: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "display.2").foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text(L10n.text("切换时保留扩展屏"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 4)
                Text(L10n.text("可选")).font(.system(size: 11))
                    .foregroundStyle(muted).fixedSize()
            }
            Text(L10n.text("在达芬奇和桌面之间切换时，可保留窗口位置，减少外屏闪黑。需要时再从「…」开启。"))
                .foregroundStyle(muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                Button(L10n.text("暂不开启"), action: presentation.dismissTip)
                Button(L10n.text("查看用法"), action: presentation.openGuide)
            }
            .buttonStyle(PanelGlassButton())
            Divider()
            Label(L10n.text("关闭后，点菜单栏图标可重新打开映桥。"), systemImage: "menubar.arrow.up.rectangle")
                .font(.system(size: 11.5)).foregroundStyle(muted)
                .fixedSize(horizontal: false, vertical: true)
                .help(L10n.text("关闭窗口后，映桥仍在菜单栏运行。点击菜单栏图标可重新打开，拖动窗口顶部可移动窗口。"))
        }
        .font(.system(size: 12))
    }

    private var switchingGuide: some View {
        ViewThatFits(in: .vertical) {
            guideContent
            ScrollView {
                guideContent.padding(.trailing, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .layoutPriority(-1)
    }

    private var guideContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.text("切到达芬奇时保留扩展屏和窗口位置，减少外屏闪黑。鼠标和窗口仍可移入隐藏的桌面。"))
            guideStep(1, title: "DaVinci Resolve") {
                Text(L10n.text("偏好设置 › 系统 › 视频和音频I/O"))
                    .fontWeight(.medium).foregroundStyle(ink)
                Text(L10n.text("勾选「%@」并保存。切到其他应用即释放上屏卡。",
                               L10n.text("若Resolve处于空闲状态，停止从视频I/O卡输出图像")))
            }
            guideStep(2, title: L10n.text("映桥")) {
                Text(L10n.text("在「…」中开启「%@」，再点一次「%@」。切到达芬奇看项目画面，离开后，上屏卡空闲时会自动恢复桌面。",
                               L10n.text("切换时保留扩展屏"), L10n.text("扩展屏")))
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(muted)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func guideStep(_ number: Int, title: String, @ViewBuilder text: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "\(number).circle.fill")
                .foregroundStyle(Color.accentColor).font(.system(size: 15, weight: .medium))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.semibold).foregroundStyle(ink)
                text()
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Keep language selection in the panel. Output statistics can update
    // without replacing a live submenu or changing its tracking region.
    private var languageChoices: some View {
        VStack(spacing: 8) {
            languageChoice(.system)
            Divider()
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 6) {
                ForEach(AppLanguage.allCases.dropFirst(), id: \.self) { item in
                    languageChoice(item)
                }
            }
            HStack {
                Spacer()
                Button(L10n.text("完成")) { presentation.page = .main }
                    .buttonStyle(PanelGlassButton(prominent: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func languageChoice(_ item: AppLanguage) -> some View {
        let chosen = language.selection == item
        return Button { language.selection = item } label: {
            HStack(spacing: 5) {
                Text(verbatim: item.title)
                    .lineLimit(1).minimumScaleFactor(0.80)
                Spacer(minLength: 0)
                Image(systemName: "checkmark").fontWeight(.semibold)
                    .opacity(chosen ? 1 : 0).accessibilityHidden(true)
            }
            .font(.system(size: 12.5, weight: chosen ? .semibold : .regular))
            .padding(.horizontal, 11).frame(height: 30)
            .contentShape(Capsule())
        }
        .buttonStyle(LanguageButton(chosen: chosen))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func showOptions() {
        guard !showingOptions else { return }
        showingOptions = true
    }

    // Snapshot the controls once on open. A native menu does not need a
    // second SwiftUI hierarchy or any further updates while tracking.
    private func optionsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let auto = automatic, low = controller.lowLatency, hiDPI = controller.hiDPI
        let testing = controller.isTesting, timing = controller.timing, canTime = controller.canTime
        menu.command(L10n.text("随达芬奇启动和退出自动切换"), checked: auto) {
            controller.setAutomatic(!auto)
        }
        let keep = controller.keepDesktop
        menu.command(L10n.text("切换时保留扩展屏"), checked: keep) {
            presentation.dismissTip()
            controller.setKeepDesktop(!keep)
        }.toolTip = L10n.text("减少切换时的闪黑。未显示扩展屏时，指针和窗口仍可移入。")
        menu.command(L10n.text("达芬奇切换指南") + "…", symbol: "questionmark.circle") {
            presentation.openGuide()
        }.toolTip = L10n.text("要在项目打开时切换到扩展屏或镜像，请在达芬奇中打开以下设置。")
        menu.addItem(.separator())
        menu.command(L10n.text("色彩设置") + "…", symbol: "paintpalette", key: ",") { presentation.page = .color }
        menu.command(L10n.text("优先低延迟") + " · " + L10n.text("出现黑帧时请关闭"), checked: low) {
            controller.setLowLatency(!low)
        }.toolTip = L10n.text("50 fps 及以上减少一帧缓冲。画质不变，高负载下可能出现卡顿。")
        menu.command(L10n.text("全屏菜单栏") + "…", symbol: "menubar.rectangle") { presentation.page = .menuBar }
        menu.command(L10n.text("扩展屏 HiDPI（960 × 540）"), checked: hiDPI,
                     enabled: !transitioning && controller.selectedSource != .mirror) {
            controller.setHiDPI(!hiDPI)
        }.toolTip = L10n.text("以两倍像素渲染，界面放大，信号仍为 1920 × 1080。切换时扩展屏会重连。")
        let clock = timing ? "结束双屏延迟测试" : (canTime ? "双屏延迟测试…" : "双屏延迟测试（需开启扩展屏）")
        menu.command(L10n.text(clock), symbol: timing ? "stop.circle" : "stopwatch",
                     enabled: timing || canTime, run: controller.toggleClock)
        menu.command(L10n.text("测试图"), checked: testing, enabled: testing || (controller.connected && !transitioning)) {
            if controller.isTesting == testing { controller.toggleTest() }
        }
        menu.addItem(.separator())
        menu.command(L10n.text("语言…"), symbol: "globe") { presentation.page = .languages }
        menu.command(L10n.text("排列显示器…"), symbol: "display.2", run: controller.openDisplays)
        menu.command(L10n.text("刷新设备状态"), symbol: "arrow.clockwise", key: "r",
                     enabled: !transitioning, run: controller.refresh)
        menu.addItem(.separator())
        menu.addItem(withTitle: L10n.versionLabel(Bundle.main.infoDictionary),
                     action: nil, keyEquivalent: "").isEnabled = false
        menu.command(L10n.text("退出映桥"), key: "q", run: quit)
        return menu
    }

    private var rateMenu: some View {
        Menu {
            ForEach(OutputPreferences.rates, id: \.self) { rate in
                Toggle("1080p" + rateNumber(rate), isOn: Binding(
                    get: { controller.fps == rate },
                    set: { if $0 { controller.setFPS(rate) } }
                ))
            }
        } label: {
            Text(rateText(controller.fps))
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(ink)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PanelGlassMenuButton())
        .fixedSize()
        .disabled(transitioning)
        .accessibilityLabel(L10n.text("扩展屏帧率"))
        .accessibilityValue(rateText(controller.fps))
    }

    private func rateNumber(_ value: Double) -> String {
        value == 59.94 ? "59.94" : String(Int(value))
    }

    private func rateText(_ value: Double) -> String { rateNumber(value) + " fps" }

    private var needsAction: Bool {
        [.permission, .busy, .offline, .error].contains(controller.phase)
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                statusIcon.frame(width: 14).accessibilityHidden(true)
                Text(L10n.status(controller.status))
                    .font(.system(size: 12.5, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                if automatic && !controller.isTesting {
                    Text(L10n.text("自动")).font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(ink.opacity(0.09), in: Capsule())
                        .help(L10n.text("达芬奇启动时让出设备，退出后恢复扩展屏。"))
                }
                Spacer(minLength: 0)
                if controller.phase == .running && controller.measuredFPS > 0 {
                    Text("\(controller.measuredFPS, specifier: "%.2f") fps")
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(muted)
                        .help(controller.rateHelp)
                } else if controller.waitingForExtension {
                    Button(L10n.text("取消"), action: controller.cancelWaitingOutput)
                        .buttonStyle(PanelGlassButton()).fixedSize()
                        .accessibilityLabel(L10n.text("取消等待扩展屏"))
                }
            }
            if let message = controller.clockError, controller.phase == .running {
                Text(L10n.status(message)).font(.system(size: 12)).foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let waiting = controller.waitingMirror {
                HStack(spacing: 8) {
                    Text(waiting).font(.system(size: 12, weight: .medium))
                        .lineLimit(2).truncationMode(.middle).help(waiting)
                    Spacer(minLength: 0)
                    Button(L10n.text("取消"), action: controller.cancelWaitingOutput)
                        .buttonStyle(PanelGlassButton()).fixedSize()
                        .accessibilityLabel(L10n.text("取消等待镜像"))
                }
            }
            if needsAction {
                Text(L10n.status(controller.detail))
                    .font(.system(size: 12)).foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                if controller.phase == .busy && (controller.waitingForExtension || controller.waitingMirror != nil) {
                    Button(L10n.text("达芬奇切换指南") + "…", action: presentation.openGuide)
                        .buttonStyle(PanelGlassButton())
                }
                if controller.phase == .permission && !controller.hasPermission {
                    Button(L10n.text("设置屏幕录制权限…"), action: controller.requestPermission)
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.capsule)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(automatic && !needsAction && !controller.isTesting
              ? L10n.text("达芬奇启动时让出设备，退出后恢复扩展屏。") : L10n.status(controller.detail))
    }

    @ViewBuilder private var statusIcon: some View {
        switch controller.phase {
        case .starting, .stopping: ProgressView().controlSize(.small)
        case .running: Image(systemName: "checkmark.circle.fill").foregroundStyle(dark ? .mint : Color(red: 0, green: 0.50, blue: 0.29))
        case .idle: Image(systemName: "pause.circle.fill").foregroundStyle(muted)
        case .busy: Image(systemName: "clock.fill").foregroundStyle(.orange)
        case .offline: Image(systemName: "slash.circle.fill").foregroundStyle(muted)
        case .permission: Image(systemName: "lock.fill").foregroundStyle(ink)
        case .error: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
        }
    }
}

// The anchor only positions the menu. It sits outside the animated label
// so the popup cannot change the button geometry or intercept its clicks.
private struct OptionsAnchor: NSViewRepresentable {
    @Binding var isPresented: Bool
    let makeMenu: () -> NSMenu

    func makeNSView(context: Context) -> AnchorView { AnchorView() }

    func updateNSView(_ view: AnchorView, context: Context) {
        view.makeMenu = makeMenu
        // This update is delivered with the released button face. In
        // particular, never begin menu tracking from the button's action.
        if isPresented {
            let flag = $isPresented
            view.schedulePresentation { flag.wrappedValue = false }
        }
    }

    final class AnchorView: NSView {
        var makeMenu: (() -> NSMenu)?
        private var presenting = false

        func schedulePresentation(onDismiss: @escaping () -> Void) {
            guard !presenting else { return }
            presenting = true
            // Run after the current SwiftUI transaction, outside a main
            // dispatch block. No sleep or dependence on another mouse event.
            let timer = Timer(timeInterval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    defer {
                        onDismiss()
                        self?.presenting = false
                    }
                    self?.present()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
        }

        private func present() {
            guard let window, window.isVisible, let menu = makeMenu?() else { return }
            window.displayIfNeeded()
            let y = isFlipped ? bounds.maxY + 4 : bounds.minY - 4
            menu.popUp(positioning: nil, at: NSPoint(x: bounds.minX, y: y), in: self)
        }

        // Keep the menu's own shortcuts available while it is closed.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command,
               let key = event.charactersIgnoringModifiers, [",", "r", "q"].contains(key),
               let menu = makeMenu?() {
                menu.update()
                if menu.performKeyEquivalent(with: event) { return true }
            }
            return super.performKeyEquivalent(with: event)
        }
    }
}

private struct PanelMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

struct PanelGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Only legacy pull-down controls need a menu-tracking pulse. Styled
    // buttons use their own press state.
    var isPressed: Bool? = nil
    private var held: Bool { isPressed == true }
    @State private var hovering = false
    @State private var pulse = 0

    func body(content: Content) -> some View {
        let raised = !reduceMotion && (hovering || held)
        return face(content)
            .shadow(color: .black.opacity(raised ? 0.18 : 0), radius: raised ? 4 : 1, y: raised ? 3 : 1)
            .scaleEffect(raised ? (held ? 1.10 : 1.045) : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.42), value: raised)
            .animation(reduceMotion ? nil : .spring(duration: 0.26, bounce: 0.4), value: held)
            .keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: pulse) { view, size in
                view.scaleEffect(x: size.width, y: size.height)
            } keyframes: { _ in
                GlassPulse()
            }
            .onHover { hovering = $0 }
            .onChange(of: held) { _, pressed in
                if pressed && !reduceMotion { pulse &+= 1 }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
                if isPressed == nil && hovering && !reduceMotion { pulse &+= 1 }
            }
    }

    @ViewBuilder private func face(_ content: Content) -> some View {
        if opaque {
            content.background(.primary.opacity(0.12), in: Capsule())
        } else {
            content
                .background { GlassReflection() }
                .glassEffect(.regular.interactive(), in: .capsule)
                .overlay(Capsule().strokeBorder(
                    LinearGradient(colors: [.white.opacity(hovering || held ? 0.90 : 0.55),
                                            .clear, .white.opacity(hovering || held ? 0.56 : 0.25)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: hovering || held ? 1.2 : 0.75).allowsHitTesting(false))
        }
    }
}

/// Keep the full capsule inside Menu's button so the glass and the click
/// target have the same bounds. PanelGlass still pulses on menu tracking.
struct PanelGlassMenuButton: ButtonStyle {
    var expanded = false

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.label
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .bold))
                .frame(width: 8)
                .accessibilityHidden(true)
        }
        .padding(.leading, 13)
        .padding(.trailing, 14)
        .frame(maxWidth: expanded ? 210 : nil, minHeight: expanded ? 28 : 30)
        .contentShape(Capsule())
        .modifier(PanelGlass())
    }
}

struct PanelGlassButton: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .frame(height: 30)
            .contentShape(Capsule())
            .foregroundStyle(prominent || scheme == .dark ? Color.white : Color.black)
            .background {
                if prominent { Capsule().fill(Color(red: 0, green: 0.32, blue: 0.76)) }
            }
            .modifier(PanelGlass(isPressed: configuration.isPressed))
    }
}

private struct LanguageButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let chosen: Bool
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(chosen ? Color.white : .primary)
            .background {
                Capsule().fill(chosen ? Color(red: 0, green: 0.36, blue: 0.79) :
                    .primary.opacity(configuration.isPressed ? 0.2 : hovering ? 0.11 : 0.045))
            }
            .scaleEffect(reduceMotion ? 1 : configuration.isPressed ? 0.94 : hovering ? 1.035 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.40), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .spring(duration: 0.29, bounce: 0.32), value: hovering)
            .onHover { hovering = $0 }
    }
}
