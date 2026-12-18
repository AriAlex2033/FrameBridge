import SwiftUI

struct MenuBarOptions: View {
    let muted: Color
    let finish: () -> Void
    @State private var autoHides = true
    @State private var canReload = false
    @State private var confirmation: pid_t?
    @ObservedObject private var recovery = MenuBarRecovery.system
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(L10n.text("全屏时自动隐藏"), isOn: Binding(get: { autoHides }, set: change))
                .toggleStyle(.switch)
                .font(.system(size: 13, weight: .medium))
                .disabled(recovery.reloading || confirmation != nil)
            Text(L10n.text("此设置适用于所有显示器上的全屏窗口。将指针移到屏幕最顶边显示菜单栏，移出菜单区域后自动收起。"))
                .foregroundStyle(muted)
            if let message {
                Text(L10n.text(message)).foregroundStyle(muted)
            }
            if let pid = confirmation {
                Divider()
                Text(L10n.text("重新载入菜单栏？")).fontWeight(.semibold)
                Text(L10n.text("如果菜单栏卡在顶部，可以重新载入。所有屏幕的菜单栏会短暂消失，打开的菜单会关闭。"))
                    .foregroundStyle(muted)
                HStack {
                    Button(L10n.text("取消")) { confirmation = nil }
                        .keyboardShortcut(.defaultAction)
                    Spacer()
                    Button(L10n.text("重新载入")) { reload(pid) }
                }
                .buttonStyle(PanelGlassButton())
            } else {
                HStack {
                    if recovery.reloading {
                        ProgressView().controlSize(.small)
                    } else if autoHides && canReload {
                        Button(L10n.text("重新载入菜单栏…")) {
                            message = nil
                            confirmation = recovery.candidate()
                            if confirmation == nil { refresh() }
                        }
                        .buttonStyle(PanelGlassButton())
                    }
                    Spacer(minLength: 4)
                    Button(L10n.text("完成"), action: finish)
                        .buttonStyle(PanelGlassButton(prominent: true))
                        .keyboardShortcut(.defaultAction)
                        .fixedSize()
                }
            }
        }
        .font(.system(size: 12))
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { refresh() }
        .onChange(of: recovery.reloading) { _, busy in if !busy { refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in confirmation = nil }
        .onReceive(DistributedNotificationCenter.default().publisher(for: FullScreenMenuBar.didChange)
            .receive(on: RunLoop.main)) { _ in refresh() }
    }

    private func refresh() {
        autoHides = FullScreenMenuBar.system.autoHides
        canReload = recovery.available
        if !autoHides { confirmation = nil }
    }

    private func change(_ enabled: Bool) {
        message = FullScreenMenuBar.system.setAutoHide(enabled) ? nil : "未能更新设置。请在系统设置中检查菜单栏选项。"
        refresh()
    }

    private func reload(_ pid: pid_t) {
        guard confirmation == pid, !recovery.reloading else { return }
        confirmation = nil
        Task { @MainActor in
            let success = await recovery.reload(confirmedPID: pid)
            message = success ? "菜单栏已重新载入。请重新进入全屏。" : "无法重新载入菜单栏。请稍后重试。"
        }
    }
}
