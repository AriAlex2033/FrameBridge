import QuartzCore
import AppKit

// An offscreen window gives the real Backdrop a local pointer source without
// moving the system cursor or opening a menu on the user's desktop.
@MainActor private final class PointerWindow: NSWindow {
    var point = NSPoint.zero
    override var isVisible: Bool { true }
    override var mouseLocationOutsideOfEventStream: NSPoint { point }
}

@main @MainActor struct HeaderMotionTests {
    static func checkMenuHover() {
        _ = NSApplication.shared
        let window = PointerWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 90),
                                   styleMask: .borderless, backing: .buffered, defer: true)
        let view = HeaderGlass.Backdrop(frame: NSRect(x: 130, y: 20, width: 44, height: 44))
        window.contentView!.addSubview(view)
        let face = view.subviews[0], light = face.subviews.last!.layer!
        func sample(_ x: CGFloat, _ y: CGFloat, seconds: Double = 0.08) {
            window.point = NSPoint(x: x, y: y)
            let end = Date(timeIntervalSinceNow: seconds)
            while Date() < end { _ = RunLoop.main.run(mode: .eventTracking, before: end) }
        }
        window.point = NSPoint(x: 152, y: 42)
        view.update(.pressed, trackingMenu: false, reduceMotion: false, opaque: false)
        view.update(.rest, trackingMenu: true, reduceMotion: false, opaque: false)
        sample(152, 42, seconds: 0.75)
        precondition(light.opacity == 1 && light.animation(forKey: HeaderMotion.lightKey) == nil)
        precondition(CATransform3DIsIdentity(face.layer!.transform))
        sample(166, 56) // Outside the circle, still inside the square.
        precondition(light.opacity == 0)
        sample(139, 42)
        precondition(light.opacity == 1 && light.animation(forKey: HeaderMotion.lightKey) == nil)
        view.update(.rest, trackingMenu: false, reduceMotion: false, opaque: false)
        precondition(light.opacity == 1)
        sample(80, 42)
        precondition(light.opacity == 1, "menu sampler must stop on dismissal")
        view.update(.rest, trackingMenu: false, reduceMotion: false, opaque: false)
        precondition(light.opacity == 0)
        view.update(.hover, trackingMenu: true, reduceMotion: false, opaque: false)
        precondition(light.opacity == 0, "keyboard invocation away from the control")
        view.removeFromSuperview()
        sample(152, 42)
        precondition(light.opacity == 0)
    }

    static func main() {
        checkMenuHover()
        let bounds = CGRect(x: 0, y: 0, width: 44, height: 44)
        precondition(HeaderMotion.contains(CGPoint(x: 22, y: 22), in: bounds))
        precondition(HeaderMotion.contains(CGPoint(x: 7, y: 22), in: bounds))
        precondition(!HeaderMotion.contains(CGPoint(x: 6, y: 22), in: bounds))
        precondition(!HeaderMotion.contains(CGPoint(x: 9, y: 9), in: bounds))
        for anchor in [CGPoint.zero, CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0, y: 1)] {
            let layer = CALayer()
            layer.bounds = CGRect(x: 0, y: 0, width: 30, height: 30)
            layer.anchorPoint = anchor
            let light = CALayer()
            light.opacity = 0
            var motion = HeaderMotion()
            func frames() -> [CATransform3D] {
                let a = layer.animation(forKey: HeaderMotion.key) as! CAKeyframeAnimation
                let transforms = (a.values as! [NSValue]).map { $0.caTransform3DValue }
                precondition(a.duration < 0.6 && a.isRemovedOnCompletion)
                if let times = a.keyTimes { precondition(times.count == transforms.count) }
                precondition(CATransform3DEqualToTransform(transforms.last!, layer.transform))
                for t in transforms {
                    let x = (0.5 - anchor.x) * 30, y = (0.5 - anchor.y) * 30
                    precondition(abs(x * t.m11 + t.m41 - x) < 0.001)
                    precondition(abs(y * t.m22 + t.m42 - y) < 0.001)
                }
                return transforms
            }

            func checkLight(_ lit: Bool) {
                precondition(light.opacity == (lit ? 1 : 0))
                if lit { precondition(light.animation(forKey: HeaderMotion.lightKey) == nil) }
            }

            func update(_ state: HeaderMotion.State, inside: Bool = true, reduced: Bool = false) {
                motion.update(layer, reflection: light, state: state, pointerInside: inside, reduceMotion: reduced)
            }

            update(.hover)
            update(.pressed)
            checkLight(true)
            let press = frames()
            precondition(press[1].m11 > 1.1 && press[1].m22 < 0.95)
            precondition(press[2].m22 > 1.2 && press[3].m22 < 1)
            precondition(layer.transform.m11 > layer.transform.m22 && layer.transform.m22 > 1)

            // A panel refresh while held must not replay the press.
            layer.removeAnimation(forKey: HeaderMotion.key)
            update(.pressed)
            precondition(layer.animation(forKey: HeaderMotion.key) == nil)

            // The open menu forces a round shape but must leave the light on.
            update(.rest)
            let release = frames()
            precondition(CATransform3DIsIdentity(layer.transform))
            precondition(release.count == 60)
            precondition(abs(release[5].m22 - 0.86) < 0.001)
            precondition(abs(release[14].m22 - 1.21) < 0.001)
            precondition(abs(release[24].m22 - 0.93) < 0.001)
            checkLight(true)

            // Pointer crossings during menu tracking must not cut the spring.
            motion.setHighlight(light, lit: false)
            checkLight(false)
            let fade = light.animation(forKey: HeaderMotion.lightKey) as! CABasicAnimation
            precondition(fade.beginTime == 0 && fade.duration > 0 && fade.duration < 0.2)
            motion.setHighlight(light, lit: true)
            checkLight(true)
            precondition(frames().count == release.count)

            // Simulate the end of Core Animation and continued menu tracking.
            layer.removeAnimation(forKey: HeaderMotion.key)
            for _ in 0..<60 { update(.rest) }
            checkLight(true)
            update(.rest, inside: false)
            checkLight(false)
            update(.rest)
            checkLight(true)
            precondition(layer.animation(forKey: HeaderMotion.key) == nil)

            // A hover can arrive between mouse-up and the menu taking over.
            update(.pressed)
            update(.hover)
            update(.rest)
            checkLight(true)
            precondition(frames().count == release.count)
            precondition(CATransform3DIsIdentity(layer.transform))

            for _ in 0..<3 {
                update(.pressed)
                checkLight(true)
                update(.rest, inside: false)
                checkLight(false)
                precondition(CATransform3DIsIdentity(layer.transform))
                precondition(layer.animationKeys() == [HeaderMotion.key])
            }
            update(.pressed, reduced: true)
            checkLight(true)
            update(.rest, reduced: true)
            checkLight(true)
            update(.rest, inside: false, reduced: true)
            checkLight(false)
            precondition(light.animation(forKey: HeaderMotion.lightKey) == nil)
            precondition(CATransform3DIsIdentity(layer.transform) && layer.animationKeys()?.isEmpty != false)
        }
        print("PASS rate-menu pulse, fixed center, hover after release, pointer exit/reentry, rapid taps and reduced motion")
    }
}
