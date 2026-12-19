import AppKit

// NSMenuItem has a weak target. Keep each command alive for exactly the
// lifetime of its item, even when a submenu is the only thing on screen.
@MainActor private final class CommandItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, key: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(invoke), keyEquivalent: key)
        target = self
    }

    required init(coder: NSCoder) { fatalError() }
    @objc private func invoke() { run() }
}

@MainActor extension NSMenu {
    @discardableResult
    func command(_ title: String, symbol: String? = nil, key: String = "",
                 checked: Bool = false, enabled: Bool = true,
                 run: @escaping () -> Void) -> NSMenuItem {
        let item = CommandItem(title, key: key, run: run)
        if let symbol { item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        item.state = checked ? .on : .off
        item.isEnabled = enabled
        addItem(item)
        return item
    }
}

@MainActor enum StatusMenu {
    static let events: NSEvent.EventTypeMask = [.leftMouseUp, .rightMouseUp]

    static func shouldOpen(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags) -> Bool {
        type == .rightMouseUp || (type == .leftMouseUp && flags.contains(.control))
    }

    enum Selection { case extended, mirror, resolve }
    enum Action { case open, extend, resolve, automatic, lowLatency, cancelWaiting, quit }

    struct Source {
        let name: String
        let selected: Bool
        let choose: () -> Void
    }

    static func mirrors(_ sources: [Source], displays: @escaping () -> Void) -> NSMenu {
        let menu = NSMenu(title: L10n.text("镜像"))
        menu.autoenablesItems = false
        for source in sources {
            menu.command(source.name, checked: source.selected, run: source.choose)
        }
        if sources.isEmpty {
            menu.addItem(withTitle: L10n.text("没有可用的显示器"), action: nil, keyEquivalent: "").isEnabled = false
        }
        menu.addItem(.separator())
        menu.command(L10n.text("显示器设置…"), run: displays)
        return menu
    }

    static func make(selection: Selection?, automatic: Bool, lowLatency: Bool, transitioning: Bool,
                     mirrors: NSMenu, waitingMirror: String? = nil, waitingForExtension: Bool = false,
                     perform: @escaping (Action) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.command(L10n.text("打开面板"), symbol: "macwindow") { perform(.open) }
        menu.addItem(.separator())
        menu.command(L10n.text("扩展屏"), symbol: "display", checked: selection == .extended,
                     enabled: !transitioning) { perform(.extend) }
        let mirror = menu.addItem(withTitle: waitingMirror ?? L10n.text("镜像"), action: nil, keyEquivalent: "")
        mirror.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: nil)
        mirror.submenu = mirrors
        mirror.state = selection == .mirror ? .on : .off
        mirror.isEnabled = !transitioning
        if waitingMirror != nil {
            menu.command(L10n.text("取消等待镜像"), symbol: "xmark.circle") { perform(.cancelWaiting) }
        } else if waitingForExtension {
            menu.command(L10n.text("取消等待扩展屏"), symbol: "xmark.circle") { perform(.cancelWaiting) }
        }
        menu.command(L10n.text("达芬奇"), symbol: "film", checked: selection == .resolve,
                     enabled: !transitioning) { perform(.resolve) }
        menu.addItem(.separator())
        menu.command(L10n.text("随达芬奇启动和退出自动切换"), checked: automatic,
                     enabled: !transitioning) { perform(.automatic) }
        menu.command(L10n.text("优先低延迟"), checked: lowLatency) { perform(.lowLatency) }
            .toolTip = L10n.text("出现黑帧时请关闭")
        menu.addItem(.separator())
        menu.command(L10n.text("退出映桥"), key: "q") { perform(.quit) }
        return menu
    }

    // AppKit places the top corner at this point. In full screen visibleFrame
    // may include the revealed menu bar. Reserve its height in either case.
    static func origin(icon: NSRect, mouse: NSPoint, frame: NSRect, visible: NSRect,
                       barHeight: CGFloat, width: CGFloat, rtl: Bool) -> NSPoint {
        let local = frame.intersects(icon) && icon.insetBy(dx: -2, dy: -2).contains(mouse)
        let center = local ? icon.midX : mouse.x
        let bottom = min(visible.maxY, frame.maxY - barHeight, local ? icon.minY : frame.maxY)
        let left = max(visible.minX + 5, min(center - width / 2, visible.maxX - width - 5))
        return NSPoint(x: (rtl ? left + width : left).rounded(), y: floor(bottom) - 6)
    }

    static func present(_ menu: NSMenu, from button: NSStatusBarButton) {
        guard let window = button.window else { return }
        let icon = window.convertToScreen(button.convert(button.bounds, to: nil))
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? window.screen else { return }
        let point = origin(icon: icon, mouse: mouse, frame: screen.frame, visible: screen.visibleFrame,
                           barHeight: max(screen.safeAreaInsets.top, NSStatusBar.system.thickness),
                           width: menu.size.width, rtl: NSApp.userInterfaceLayoutDirection == .rightToLeft)
        menu.popUp(positioning: nil, at: point, in: nil)
    }
}
