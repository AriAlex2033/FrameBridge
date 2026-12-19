import SwiftUI
import QuartzCore

/// SwiftUI flattens the system glass when a panel isn't key, even with
/// materialActiveAppearance set to .active. Restore the missing edge light
/// behind the labels, without changing focus, geometry or the native effect.
struct GlassReflection: View {
    enum Style { case control, lens }
    var style: Style = .control
    @Environment(\.appearsActive) private var active
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if !active {
            Capsule()
                .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
                .overlay {
                    Capsule().strokeBorder(
                        LinearGradient(colors: [.white.opacity(style == .lens ? 0.42 : 0.21),
                                                .clear, .white.opacity(style == .lens ? 0.30 : 0.16)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var stops: [Gradient.Stop] {
        switch style {
        case .lens:
            return [
                .init(color: .cyan.opacity(0.90), location: 0),
                .init(color: Color(red: 0.15, green: 0.56, blue: 1), location: 0.10),
                .init(color: Color(red: 0.08, green: 0.49, blue: 1), location: 0.5),
                .init(color: Color(red: 0.05, green: 0.45, blue: 0.99), location: 0.86),
                .init(color: .cyan.opacity(0.68), location: 1)
            ]
        case .control:
            let dark = scheme == .dark
            return [
                .init(color: .white.opacity(dark ? 0.12 : 0.26), location: 0),
                .init(color: .white.opacity(dark ? 0.022 : 0.47), location: 0.13),
                .init(color: .white.opacity(dark ? 0.014 : 0.63), location: 0.48),
                .init(color: .white.opacity(dark ? 0.028 : 0.72), location: 0.85),
                .init(color: .white.opacity(dark ? 0.115 : 0.39), location: 1)
            ]
        }
    }
}

/// The frame-rate menu plays these directly in SwiftUI. The header uses
/// the same timeline on a layer so it can finish inside NSMenu's tracking loop.
struct GlassPulse: Keyframes {
    var body: some Keyframes<CGSize> {
        KeyframeTrack(\.width) {
            CubicKeyframe(1.07, duration: 0.05)
            CubicKeyframe(0.96, duration: 0.07)
            SpringKeyframe(1, duration: 0.38, spring: .bouncy)
        }
        KeyframeTrack(\.height) {
            CubicKeyframe(0.86, duration: 0.05)
            CubicKeyframe(1.21, duration: 0.09)
            CubicKeyframe(0.93, duration: 0.10)
            SpringKeyframe(1, duration: 0.35, spring: .bouncy)
        }
    }
}

/// Scale the glass only. The symbol, hit region and popup anchor stay put.
struct HeaderGlassButton: ButtonStyle {
    var trackingMenu = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let state: HeaderMotion.State = configuration.isPressed ? .pressed : hovering ? .hover : .rest
        configuration.label
            .foregroundStyle(scheme == .dark ? Color.white : Color.black)
            .frame(width: 30, height: 30)
            .background {
                HeaderGlass(state: state, trackingMenu: trackingMenu, reduceMotion: reduceMotion, opaque: opaque)
                    .frame(width: 44, height: 44)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Circle())
            .onHover { hovering = $0 }
    }
}

struct HeaderGlass: NSViewRepresentable {
    let state: HeaderMotion.State
    let trackingMenu: Bool
    let reduceMotion: Bool
    let opaque: Bool

    func makeNSView(context: Context) -> Backdrop { Backdrop(frame: .zero) }

    func updateNSView(_ view: Backdrop, context: Context) {
        view.update(state, trackingMenu: trackingMenu, reduceMotion: reduceMotion, opaque: opaque)
    }

    static func dismantleNSView(_ view: Backdrop, coordinator: ()) {
        view.stopTracking()
    }

    final class Backdrop: NSView {
        // Keep the material and its reflection alive across menu presentation.
        // Both follow the same transform. Only the reflection changes opacity.
        private let face = NSView(frame: NSRect(x: 7, y: 7, width: 30, height: 30))
        private let glass = NSHostingView(rootView: Disc(opaque: false))
        private let light = NSHostingView(rootView: Highlight(opaque: false))
        private var motion = HeaderMotion()
        private var menuTimer: Timer?

        override init(frame: NSRect) {
            super.init(frame: frame)
            face.wantsLayer = true
            face.clipsToBounds = false
            addSubview(face)
            glass.sizingOptions = []
            glass.frame = face.bounds
            face.addSubview(glass)
            light.sizingOptions = []
            light.frame = face.bounds.insetBy(dx: -7, dy: -7)
            light.wantsLayer = true
            light.layer?.opacity = 0
            face.addSubview(light)
        }

        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func update(_ state: HeaderMotion.State, trackingMenu: Bool, reduceMotion: Bool, opaque: Bool) {
            if glass.rootView.opaque != opaque {
                glass.rootView = Disc(opaque: opaque)
                light.rootView = Highlight(opaque: opaque)
            }
            guard let layer = face.layer, let reflection = light.layer else { return }
            // NSMenu takes mouse events away from SwiftUI. Sample the pointer
            // immediately on both sides of the handoff, including Escape.
            let resync = trackingMenu || menuTimer != nil
            let inside = resync ? pointerInside : state == .hover
            let pose: HeaderMotion.State = resync ? .rest : state
            motion.update(layer, reflection: reflection, state: pose,
                          pointerInside: inside, reduceMotion: reduceMotion)
            if trackingMenu { startTracking() } else { stopTracking() }
        }

        private var pointerInside: Bool {
            guard let window, window.isVisible else { return false }
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            return HeaderMotion.contains(point, in: bounds)
        }

        private func startTracking() {
            guard menuTimer == nil, window != nil else { return }
            let timer = Timer(timeInterval: 1.0 / 40, repeats: true) { [weak self] timer in
                MainActor.assumeIsolated {
                    guard let self, self.window?.isVisible == true, let reflection = self.light.layer else {
                        timer.invalidate()
                        self?.menuTimer = nil
                        return
                    }
                    self.motion.setHighlight(reflection, lit: self.pointerInside)
                }
            }
            menuTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        }

        func stopTracking() {
            menuTimer?.invalidate()
            menuTimer = nil
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { stopTracking() }
            super.viewWillMove(toWindow: newWindow)
        }
    }

    private struct Disc: View {
        let opaque: Bool
        var body: some View {
            if opaque {
                Circle().fill(.primary.opacity(0.12))
            } else {
                Color.clear
                    .glassEffect(.regular, in: .circle)
                    .overlay { GlassReflection() }
                    .overlay(rim(0.55, 0.25, width: 0.75))
            }
        }
    }

    private struct Highlight: View {
        let opaque: Bool
        var body: some View {
            if opaque {
                Circle().fill(.primary.opacity(0.10)).padding(7)
            } else {
                // Leave the interior clear so the real glass stays visible.
                Circle().fill(.black.opacity(0.18)).padding(7).blur(radius: 4).offset(y: 3)
                    .mask { Rectangle().subtracting(Circle().inset(by: 7)) }
                    .overlay { rim(0.78, 0.41, width: 1.2).padding(7) }
            }
        }
    }

    private static func rim(_ top: Double, _ bottom: Double, width: CGFloat) -> some View {
        Circle().strokeBorder(
            LinearGradient(colors: [.white.opacity(top), .clear, .white.opacity(bottom)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: width)
    }
}

/// Finite Core Animations run through AppKit menu tracking. Commit
/// the resting geometry immediately so an interrupted release is always safe.
struct HeaderMotion {
    enum State { case rest, hover, pressed }
    private var state = State.rest
    private var reduced = false
    private var releasedUnderPointer = false
    static let key = "headerBounce"
    static let lightKey = "headerReflection"

    // The glass extends into the shadow padding. The button never does.
    static func contains(_ point: CGPoint, in bounds: CGRect) -> Bool {
        hypot(point.x - bounds.midX, point.y - bounds.midY) <= 15
    }

    // A pointer crossing changes light only. Never cancel or replay a bounce.
    func setHighlight(_ reflection: CALayer, lit: Bool) {
        let target: Float = lit ? 1 : 0
        guard reflection.opacity != target || (reduced && reflection.animation(forKey: Self.lightKey) != nil) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        reflection.removeAnimation(forKey: Self.lightKey)
        reflection.opacity = target
        if !lit && !reduced {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = Float(1)
            fade.toValue = Float(0)
            fade.duration = 0.14
            fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
            reflection.add(fade, forKey: Self.lightKey)
        }
    }

    mutating func update(_ layer: CALayer, reflection: CALayer, state next: State,
                         pointerInside: Bool, reduceMotion: Bool) {
        let motionChanged = reduced != reduceMotion
        reduced = reduceMotion
        setHighlight(reflection, lit: next == .pressed || pointerInside)
        guard next != state || motionChanged else { return }
        // A mouse-up can deliver hover just before the menu takes over.
        // Return to round in both cases, without interrupting the rebound.
        let releasing = state == .pressed && next != .pressed
        let alreadyRound = releasedUnderPointer && next == .rest && !motionChanged
        releasedUnderPointer = releasing && next == .hover
        state = next
        if alreadyRound { return }

        // AppKit's backing layers need not have their anchor at the center.
        func scale(_ x: CGFloat, _ y: CGFloat) -> CATransform3D {
            var t = CATransform3DMakeScale(x, y, 1)
            t.m41 = (0.5 - layer.anchorPoint.x) * layer.bounds.width * (1 - x)
            t.m42 = (0.5 - layer.anchorPoint.y) * layer.bounds.height * (1 - y)
            return t
        }
        let start = layer.presentation()?.transform ?? layer.transform
        let end: CATransform3D
        switch releasing ? .rest : next {
        case .pressed: end = scale(1.15, 1.055)
        case .hover: end = scale(1.045, 1.045)
        case .rest: end = CATransform3DIdentity
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        layer.transform = reduceMotion ? CATransform3DIdentity : end
        layer.removeAnimation(forKey: Self.key)
        guard !reduceMotion else { return }

        let bounce = CAKeyframeAnimation(keyPath: "transform")
        var frames = [start]
        if next == .pressed {
            // Squash, spring upright, then settle into a raised, wider lens.
            frames += [scale(1.19, 0.87), scale(1.02, 1.27), scale(1.19, 0.99), scale(1.13, 1.09)]
            bounce.keyTimes = [0, 0.11, 0.30, 0.50, 0.72, 1]
            bounce.duration = 0.51
        } else if releasing {
            let timeline = KeyframeTimeline(initialValue: CGSize(width: start.m11, height: start.m22)) {
                GlassPulse()
            }
            // Sample every 10 ms, including each turning point. Core Animation
            // interpolates between samples at the display's own refresh rate.
            let steps = Int((timeline.duration * 100).rounded())
            for step in 1..<steps {
                let size = timeline.value(progress: Double(step) / Double(steps))
                frames.append(scale(size.width, size.height))
            }
            bounce.duration = timeline.duration
        } else {
            bounce.duration = 0.15
        }
        frames.append(end)
        bounce.values = frames.map { NSValue(caTransform3D: $0) }
        bounce.calculationMode = releasing ? .linear : .cubic
        layer.add(bounce, forKey: Self.key)
    }
}
