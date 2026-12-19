import AppKit
import Combine

/// Navigation is shared with the window since the close button, Escape
/// and the status item can all dismiss the same persistent hosting view.
@MainActor final class PanelPresentation: ObservableObject {
    enum Page: String {
        case main = "映桥"
        case color = "色彩设置"
        case languages = "语言"
        case menuBar = "全屏菜单栏"
        case resolveHelp = "达芬奇切换指南"
    }

    // Keep the original first-run flag so existing users skip the tip on upgrade.
    private static let tipKey = "hasSeenMenuBarTip"
    private let defaults: UserDefaults
    @Published private(set) var showTip: Bool
    @Published private(set) var limit = CGFloat.greatestFiniteMagnitude
    @Published var page: Page = .main

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showTip = !defaults.bool(forKey: Self.tipKey)
    }

    func dismissTip() {
        guard showTip else { return }
        showTip = false
        defaults.set(true, forKey: Self.tipKey)
    }

    func openGuide() {
        dismissTip()
        page = .resolveHelp
    }

    func didHide(explicitly: Bool) {
        // Switching to Resolve to follow the steps should preserve the guide.
        // Closing it deliberately should restore the controls on next open.
        guard explicitly else { return }
        dismissTip()
        if page == .resolveHelp { page = .main }
    }

    func update(for screen: NSScreen?, anchor: StatusAnchor?) {
        guard let screen else { return }
        let visible = screen.visibleFrame
        let top = min(visible.maxY - 6, anchor?.top ?? visible.maxY)
        let height = max(300, floor(top - visible.minY - 6))
        if limit != height { limit = height }
    }
}

/// The status item can be hosted by the system on a different display.
/// Keep the actual click target in screen coordinates for the life of the popup.
struct StatusAnchor {
    let cell: NSRect
    let top: CGFloat
    var x: CGFloat { cell.midX }

    init(icon: NSRect, pointer: NSPoint, screen: NSRect, visible: NSRect, barHeight: CGFloat) {
        let local = screen.intersects(icon)
        let midpoint = local ? icon.midX : pointer.x
        let bottom = min(screen.maxY - barHeight, local ? icon.minY : screen.maxY)
        // The mouse target includes the one-point rim of NSStatusBarButton
        // and the space all the way to the upper edge of the display.
        cell = NSRect(x: midpoint - icon.width / 2 - 1, y: bottom - 1,
                      width: icon.width + 2, height: screen.maxY - bottom + 1)
        top = min(visible.maxY, bottom) - 6
    }

    func contains(_ point: NSPoint) -> Bool {
        point.x >= cell.minX && point.x < cell.maxX && point.y >= cell.minY && point.y <= cell.maxY
    }
}

/// Both directions run in the same coordinate space, so a click in the
/// middle of the spring can reverse it without jumping to full size.
struct StatusPanelMotion {
    struct Pose: Equatable {
        let contraction: CGFloat
        let opacity: CGFloat
        static let open = Pose(contraction: 0, opacity: 1)
        static let closed = Pose(contraction: 1, opacity: 0)

        func frame(_ target: NSRect, anchoredAt x: CGFloat) -> NSRect {
            let scale = 1 - 0.26 * contraction
            let width = (target.width * scale).rounded()
            let height = (target.height * scale).rounded()
            let left = x + (target.minX - x) * width / target.width
            let top = target.maxY + 6 * max(0, contraction)
            return NSRect(x: left.rounded(), y: top.rounded() - height, width: width, height: height)
        }
    }

    let closing: Bool
    let initial: Pose
    var duration: TimeInterval { closing ? 0.145 : 0.29 }

    func pose(at elapsed: TimeInterval) -> Pose {
        let t = max(0, elapsed)
        guard t < duration else { return closing ? .closed : .open }
        if closing {
            let progress = pow(t / duration, 2)
            return Pose(contraction: initial.contraction + (1 - initial.contraction) * progress,
                        opacity: initial.opacity * (1 - progress))
        }
        // Keep the original single overshoot on the way in.
        let phase = 18.5 * t
        let spring = exp(-14.6 * t) * (cos(phase) + (14.6 / 18.5) * sin(phase))
        let fade = max(0, 1 - t / 0.14)
        return Pose(contraction: initial.contraction * spring,
                    opacity: 1 - (1 - initial.opacity) * fade * fade)
    }
}
