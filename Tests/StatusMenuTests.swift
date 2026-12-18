import AppKit

@main @MainActor struct StatusMenuTests {
    static func main() {
        _ = NSApplication.shared
        precondition(StatusMenu.events == [.leftMouseUp, .rightMouseUp])
        precondition(!StatusMenu.shouldOpen(.leftMouseUp, []))
        precondition(!StatusMenu.shouldOpen(.leftMouseUp, [.shift]))
        precondition(StatusMenu.shouldOpen(.leftMouseUp, [.control]))
        precondition(StatusMenu.shouldOpen(.leftMouseUp, [.control, .shift]))
        precondition(StatusMenu.shouldOpen(.rightMouseUp, []))
        precondition(!StatusMenu.shouldOpen(.rightMouseDown, []))

        for selection: StatusMenu.Selection? in [nil, .extended, .mirror, .resolve] {
            for transitioning in [false, true] {
                checkMenu(selection, automatic: true, lowLatency: false, transitioning: transitioning)
                checkMenu(selection, automatic: false, lowLatency: true, transitioning: transitioning)
            }
        }
        let pending = L10n.text("等待镜像 · %@", "Display 100%")
        var cancelled = false
        let menu = StatusMenu.make(selection: .mirror, automatic: false, lowLatency: false,
                                   transitioning: false, mirrors: NSMenu(), waitingMirror: pending) {
            if $0 == .cancelMirror { cancelled = true }
        }
        precondition(menu.item(withTitle: pending)?.state == .on)
        precondition(menu.item(withTitle: L10n.text("扩展屏"))?.state == .off)
        let cancel = menu.indexOfItem(withTitle: L10n.text("取消等待镜像"))
        precondition(cancel >= 0)
        menu.performActionForItem(at: cancel)
        precondition(cancelled)
        checkOrigin()
        print("PASS status clicks, mode and toggle actions, mirror sources, transition states and menu placement")
    }

    static func checkMenu(_ selection: StatusMenu.Selection?, automatic: Bool,
                          lowLatency: Bool, transitioning: Bool) {
        var actions: [StatusMenu.Action] = []
        var choices: [String] = []
        let sources: [StatusMenu.Source] = selection == nil ? [] : [
            .init(name: "A", selected: false) { choices.append("A") },
            .init(name: "B", selected: selection == .mirror) { choices.append("B") }
        ]
        let menu = StatusMenu.make(selection: selection, automatic: automatic, lowLatency: lowLatency,
                                   transitioning: transitioning,
                                   mirrors: StatusMenu.mirrors(sources) { choices.append("settings") }) {
            actions.append($0)
        }
        menu.update()
        let ready = !transitioning
        let rows: [(String, StatusMenu.Action?, Bool, Bool)] = [
            ("打开面板", .open, true, false),
            ("扩展屏", .extend, ready, selection == .extended),
            ("镜像", nil, ready, selection == .mirror),
            ("达芬奇", .resolve, ready, selection == .resolve),
            ("随达芬奇启动和退出自动切换", .automatic, ready, automatic),
            ("优先低延迟", .lowLatency, true, lowLatency),
            ("退出映桥", .quit, true, false)
        ]
        // All non-separator rows are commands or the mirror submenu, never live statistics.
        let items = menu.items.filter { !$0.isSeparatorItem }
        precondition(items.count == rows.count && items.last?.keyEquivalent == "q")
        var expected: [StatusMenu.Action] = []
        for (item, (title, action, enabled, checked)) in zip(items, rows) {
            precondition(item.title == L10n.text(title))
            precondition(item.isEnabled == enabled && item.state == (checked ? .on : .off))
            if action == .lowLatency { precondition(item.toolTip == L10n.text("出现黑帧时请关闭")) }
            if let action {
                precondition(item.action != nil && item.submenu == nil)
                if enabled {
                    menu.performActionForItem(at: menu.index(of: item))
                    expected.append(action)
                    precondition(actions == expected)
                }
            } else {
                guard let mirrors = item.submenu else { fatalError("Missing mirror submenu") }
                mirrors.update()
                let options = mirrors.items.filter { !$0.isSeparatorItem }
                precondition(options.count == max(1, sources.count) + 1)
                if sources.isEmpty {
                    precondition(options[0].title == L10n.text("没有可用的显示器"))
                    precondition(!options[0].isEnabled && options[0].action == nil)
                }
                for (option, source) in zip(options, sources) {
                    precondition(option.title == source.name && option.state == (source.selected ? .on : .off))
                }
                precondition(options.last?.title == L10n.text("显示器设置…"))
                if enabled {
                    for option in options where option.isEnabled {
                        mirrors.performActionForItem(at: mirrors.index(of: option))
                    }
                    precondition(choices == sources.map(\.name) + ["settings"])
                }
            }
        }
        precondition(actions == expected)
    }

    static func checkOrigin() {
        let frame = NSRect(x: -1600, y: -1200, width: 1600, height: 900)
        let visible = NSRect(x: -1540, y: -1200, width: 1540, height: 876)
        let icon = NSRect(x: -500, y: -324, width: 36, height: 24)
        func origin(_ x: CGFloat, _ button: NSRect = icon, fullScreen: Bool = false,
                    rtl: Bool = false) -> NSPoint {
            StatusMenu.origin(icon: button, mouse: NSPoint(x: x, y: -315), frame: frame,
                              visible: fullScreen ? frame : visible, barHeight: fullScreen ? 38 : 24,
                              width: 300, rtl: rtl)
        }
        // Clicking off center still anchors to the actual icon, below the menu bar.
        precondition(origin(-466) == NSPoint(x: -632, y: -330))
        precondition(origin(-466, rtl: true) == NSPoint(x: -332, y: -330))
        precondition(origin(-466, fullScreen: true).y == -344)
        precondition(origin(-466, icon.offsetBy(dx: 0, dy: -8)).y == -338)

        // The status item's backing window can belong to another display.
        let other = NSRect(x: 850, y: 1056, width: 36, height: 24)
        precondition(origin(-800, other) == NSPoint(x: -950, y: -330))
        precondition(origin(-800, other, fullScreen: true) == NSPoint(x: -950, y: -344))
        precondition(origin(-1539, other).x == visible.minX + 5)
        precondition(origin(-1, other).x + 300 == visible.maxX - 5)
        precondition(origin(-1, other, rtl: true).x == visible.maxX - 5)
    }
}
