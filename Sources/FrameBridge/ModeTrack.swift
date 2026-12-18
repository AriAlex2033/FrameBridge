import CoreGraphics

// Logical points, shared by the glass lens and the three equal hit regions.
struct ModeTrack {
    static let height: CGFloat = 39
    static let inset: CGFloat = 3
    let width: CGFloat
    var step: CGFloat { (width - 2 * Self.inset) / 3 }
    func center(_ index: Int) -> CGFloat { Self.inset + (CGFloat(index) + 0.5) * step }

    func lensX(_ x: CGFloat) -> CGFloat {
        min(center(2), max(center(0), x))
    }

    func target(_ point: CGPoint) -> Int? {
        guard point.x >= 0, point.x <= width, point.y >= 0, point.y <= Self.height else { return nil }
        if point.x < Self.inset + step { return 0 }
        if point.x < Self.inset + 2 * step { return 1 }
        return 2
    }
}

// Integrate in seconds, not frames, so dragging feels the same at 60 and 120 Hz.
// The blue fill leads. The heavier clear shell lags behind it, stretches along
// the direction of travel and contracts when the pointer stops, even while held.
struct LensMotion {
    private struct Spring {
        var value: CGFloat
        var velocity: CGFloat = 0
        mutating func step(to goal: CGFloat, omega: CGFloat, damping: CGFloat, dt: CGFloat) {
            velocity += ((goal - value) * omega * omega - 2 * damping * omega * velocity) * dt
            value += velocity * dt
        }
        func settled(at goal: CGFloat) -> Bool {
            abs(value - goal) < 0.002 && abs(velocity) < 0.1
        }
    }
    private var core: Spring
    private var shell: Spring
    private var lift = Spring(value: 0)
    private var stretch = Spring(value: 0)
    private var aim: CGFloat
    private var age: CGFloat = 0
    private var fingerSpeed: CGFloat = 0
    private(set) var held = false

    init(center: CGFloat) {
        core = Spring(value: center)
        shell = core
        aim = center
    }

    mutating func drag(to x: CGFloat, speed: CGFloat) {
        if !held {
            held = true
            age = 0
            lift.velocity = -8
        }
        aim = x
        fingerSpeed = speed.isFinite ? min(2200, abs(speed)) : 0
    }

    mutating func release(to x: CGFloat) {
        held = false
        fingerSpeed = 0
        aim = x
    }

    mutating func advance(_ interval: CGFloat) {
        var remaining = min(interval, 0.1)
        while remaining > 0 {
            let dt = min(remaining, 1.0 / 240)
            remaining -= dt
            age += dt
            core.step(to: aim, omega: held ? 94 : 32, damping: held ? 0.84 : 0.68, dt: dt)
            shell.step(to: aim, omega: held ? 53 : 26, damping: held ? 0.76 : 0.52, dt: dt)
            // A quick click still has a visible compress / lift / settle cycle.
            let compression: CGFloat = age < 0.042 ? -0.34 : 1
            lift.step(to: held || age < 0.13 ? compression : 0, omega: 32, damping: 0.52, dt: dt)
            let speed = max(fingerSpeed, abs(shell.velocity))
            let strain = min(1, speed / 1500)
            stretch.step(to: strain, omega: 41, damping: 0.56, dt: dt)
            fingerSpeed *= exp(-dt * 24)
        }
    }

    var settled: Bool {
        core.settled(at: aim) && shell.settled(at: aim) &&
            lift.settled(at: held ? 1 : 0) && stretch.settled(at: 0)
    }

    struct Pose {
        let fillX, glassX, width, height, elevation, lean: CGFloat
    }
    func pose(in track: ModeTrack) -> Pose {
        let h = ModeTrack.height - 2 * ModeTrack.inset
        let a = max(-0.4, min(1.18, lift.value))
        let b = max(-0.16, min(1.1, stretch.value))
        let w = track.step * (1 + 0.17 * a + 0.37 * b)
        // Keep the rim inside the panel without losing the edge bounce.
        let limit = max(0, (track.width - w) * 0.5 + 10)
        let glass = track.width * 0.5 + min(limit, max(-limit, shell.value - track.width * 0.5))
        return Pose(fillX: min(track.center(2)+6, max(track.center(0)-6, core.value)),
                    glassX: glass, width: w, height: h * (1 + 0.48 * a - 0.17 * b),
                    elevation: max(0, a), lean: min(1, max(-1, (core.value - shell.value) / 22)))
    }
}
