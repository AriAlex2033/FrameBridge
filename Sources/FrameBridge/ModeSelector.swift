import SwiftUI
import QuartzCore

/// All three actions share a lens. A drag is only a preview until mouse-up.
/// In particular, passing over Mirror must never start capturing another display.
struct ModeSelector: View {
    let controller: Controller
    let source: StatusMenu.Selection?
    let transitioning: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorScheme) private var scheme
    @GestureState private var contact: CGPoint?
    @State private var hover: Int?
    @StateObject private var motion = LensAnimator()
    @StateObject private var mirrorMenu = MirrorMenu()
    private let labels = ["扩展屏", "镜像", "达芬奇"]
    private let symbols = ["display", "rectangle.on.rectangle", "film"]
    private let tips = ["手动输出独立扩展屏", "选择要镜像的屏幕", "停止扩展并释放上屏卡"]

    private var selection: Int? {
        switch source {
        case .extended: return 0
        case .mirror: return 1
        case .resolve: return 2
        case nil: return nil
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let track = ModeTrack(width: proxy.size.width)
            let target = contact.flatMap(track.target)
            let active = target ?? selection
            let pressing = target != nil
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(scheme == .dark ? 0.12 : 0.085))
                    .overlay(Capsule().strokeBorder(.primary.opacity(0.06), lineWidth: 0.6))
                    .padding(.horizontal, 0.5)
                if let active {
                    let rest = LensMotion(center: track.center(active)).pose(in: track)
                    let pose = reduceMotion ? rest : motion.pose ?? rest
                    lens(pose, track: track).allowsHitTesting(false)
                }
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { index in
                        Button { choose(index) } label: {
                            HStack(spacing: 5) {
                                Image(systemName: symbols[index]).font(.system(size: 13, weight: .medium))
                                Text(L10n.text(labels[index])).lineLimit(1).minimumScaleFactor(0.77)
                                if index == 1 {
                                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                                }
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(active == index ? Color.white : Color.primary)
                            .padding(.horizontal, 4)
                            .frame(width: track.step, height: ModeTrack.height)
                            .background {
                                if hover == index && active != index && !pressing {
                                    Capsule().fill(.primary.opacity(0.065)).padding(3)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(index == 1 && transitioning)
                        .accessibilityLabel(L10n.text(labels[index]))
                        .accessibilityAddTraits(selection == index ? .isSelected : [])
                        .help(L10n.text(tips[index]))
                    }
                }
                .padding(.horizontal, ModeTrack.inset)
                // One pointer surface avoids committing the press and the release
                // separately. Native buttons underneath remain keyboard / AX actions.
                Color.clear.contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point): hover = track.target(point)
                        case .ended: hover = nil
                        }
                    }
                    .gesture(DragGesture(minimumDistance: 0)
                        .updating($contact) { gesture, value, _ in value = gesture.location }
                        .onChanged { gesture in
                            guard !reduceMotion else { return }
                            let x = track.lensX(gesture.location.x)
                            motion.drag(track, start: selection.map(track.center) ?? x,
                                        x: x, speed: gesture.velocity.width,
                                        screen: mirrorMenu.anchor?.window?.screen)
                        }
                        .onEnded { gesture in
                            let index = track.target(gesture.location)
                            let commit = (index == 0 || index == 2) ? index : selection
                            if !reduceMotion { motion.release(commit.map(track.center)) }
                            if let index { choose(index) }
                        })
                    .accessibilityHidden(true)
                    .help(hover.map { L10n.text(tips[$0]) } ?? L10n.text("工作模式"))
            }
            .background(MenuAnchor(menu: mirrorMenu))
            .onChange(of: contact == nil) { _, ended in
                if ended && motion.isDragging { motion.release(selection.map(track.center)) }
            }
            .onChange(of: selection) { old, new in
                guard !reduceMotion, !motion.isDragging, let new, let old else { return }
                motion.move(track, from: track.center(old), to: track.center(new),
                            screen: mirrorMenu.anchor?.window?.screen)
            }
            .onDisappear { motion.reset() }
        }
        .frame(height: ModeTrack.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.text("工作模式"))
    }

    private func lens(_ pose: LensMotion.Pose, track: ModeTrack) -> some View {
        let lift = pose.elevation
        let mid = ModeTrack.height / 2
        let accent = LinearGradient(colors: [Color(red: 0.03, green: 0.46, blue: 0.95),
                                              Color(red: 0.0, green: 0.32, blue: 0.78)],
                                    startPoint: .top, endPoint: .bottom)
        return ZStack {
            // The fill stays inside the track. The lens is taller and follows
            // a different spring, revealing a band of the actual track through it.
            Capsule().fill(accent)
                .frame(width: track.step, height: mid * 2 - 6 - 4 * lift)
                .position(x: pose.fillX, y: mid)
            if !opaque {
                Capsule().fill(.clear)
                    .glassEffect(.clear, in: .capsule)
                    .overlay { GlassReflection(style: .lens) }
                    .overlay {
                        Capsule().strokeBorder(
                            AngularGradient(colors: [.white.opacity(0.14), .white.opacity(0.9),
                                                      .cyan.opacity(0.52), .white.opacity(0.08),
                                                      .white.opacity(0.92), .white.opacity(0.14)],
                                            center: .center, angle: .degrees(34 * pose.lean)),
                            lineWidth: 0.75 + lift * 0.75)
                    }
                    .overlay {
                        Capsule().strokeBorder(
                            LinearGradient(colors: [.black.opacity(0.24), .clear, .white.opacity(0.38)],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 3.5)
                            .blur(radius: 2).clipShape(Capsule()).opacity(lift)
                    }
                    .frame(width: pose.width, height: pose.height)
                    .shadow(color: .black.opacity(0.14 + 0.14 * lift),
                            radius: 2 + 5 * lift, x: -3 * pose.lean, y: 1 + 5 * lift)
                    .position(x: pose.glassX, y: mid)
            }
        }
    }

    private func choose(_ index: Int) {
        switch index {
        case 0: controller.select(.desktop)
        case 1 where !transitioning:
            // Leave the gesture update before starting AppKit's menu tracking loop.
            DispatchQueue.main.async {
                mirrorMenu.show(controller)
            }
        case 2: controller.select(.resolve)
        default: break
        }
    }
}

// A display link only runs while a spring is moving. Tracking mode keeps
// settling the shell even when AppKit opens the mirror source menu.
@MainActor private final class LensAnimator: NSObject, ObservableObject {
    @Published private(set) var pose: LensMotion.Pose?
    private var motion = LensMotion(center: 0)
    private var track = ModeTrack(width: 0)
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    var isDragging: Bool { motion.held }

    func drag(_ track: ModeTrack, start: CGFloat, x: CGFloat, speed: CGFloat, screen: NSScreen?) {
        if pose == nil { motion = LensMotion(center: start) }
        self.track = track
        motion.drag(to: x, speed: speed)
        run(screen)
    }

    func move(_ track: ModeTrack, from: CGFloat, to: CGFloat, screen: NSScreen?) {
        if pose == nil { motion = LensMotion(center: from) }
        self.track = track
        motion.release(to: to)
        run(screen)
    }

    func release(_ x: CGFloat?) {
        guard let x, track.width > 0 else { reset(); return }
        motion.release(to: x)
        run(nil)
    }

    private func run(_ screen: NSScreen?) {
        guard link == nil, let screen = screen ?? NSScreen.main else { return }
        let displayLink = screen.displayLink(target: self, selector: #selector(tick(_:)))
        link = displayLink
        last = CACurrentMediaTime()
        displayLink.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ displayLink: CADisplayLink) {
        let now = displayLink.targetTimestamp
        motion.advance(now - last)
        last = now
        pose = motion.pose(in: track)
        if motion.settled {
            stop()
            if !motion.held { pose = nil }
        }
    }

    private func stop() {
        link?.invalidate()
        link = nil
    }

    func reset() {
        stop()
        motion = LensMotion(center: 0)
        pose = nil
    }
}

private struct MenuAnchor: NSViewRepresentable {
    let menu: MirrorMenu
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        menu.anchor = view
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor private final class MirrorMenu: NSObject, ObservableObject {
    weak var anchor: NSView?

    func show(_ controller: Controller) {
        guard let view = anchor, view.window?.isVisible == true, !controller.switching else { return }
        let menu = controller.mirrorChoices()
        menu.popUp(positioning: nil, at: NSPoint(x: view.bounds.width / 3,
                   y: view.isFlipped ? view.bounds.maxY + 3 : -3), in: view)
    }
}

extension Controller {
    var switching: Bool { phase == .starting || phase == .stopping }

    var selectedSource: StatusMenu.Selection? {
        if isTesting { return nil }
        if selectedMirrorID != 0 { return .mirror }
        return (mode == .auto ? automaticSource : mode) == .desktop ? .extended : .resolve
    }

    func mirrorChoices() -> NSMenu {
        // Keep the original UUID-bound selection. mirror(_:) revalidates it
        // against the live display list if a screen goes away during tracking.
        let choices = outputs.map { target in
            StatusMenu.Source(name: target.name, selected: !isTesting && selectedMirrorID == target.id) { [weak self] in
                guard let self, !self.switching else { return }
                self.mirror(target)
            }
        }
        return StatusMenu.mirrors(choices, displays: openDisplays)
    }
}
