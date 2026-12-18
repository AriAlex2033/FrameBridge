import CoreGraphics

@main struct ModeTrackTests {
    static func main() {
        for width: CGFloat in [266, 296, 324, 358.5] {
            let track = ModeTrack(width: width)
            func pick(_ x: CGFloat, _ y: CGFloat = 20) -> Int? { track.target(CGPoint(x: x, y: y)) }
            for index in 0...2 {
                let center = track.center(index)
                precondition(pick(center) == index && track.lensX(center) == center)
                precondition(pick(center - track.step/2 + 0.01) == index)
                precondition(pick(center + track.step/2 - 0.01) == index)
            }
            precondition(pick(0) == 0 && pick(width) == 2)
            precondition(track.lensX(-12) == track.center(0) && track.lensX(width+5) == track.center(2))
            precondition(pick(-1) == nil && pick(width+1) == nil)
            precondition(pick(width/2, -1) == nil && pick(width/2, ModeTrack.height+1) == nil)
        }
        for refresh: CGFloat in [60, 120] { checkMotion(refresh) }
        print("Mode track, drag cancellation and velocity-dependent springs passed")
    }

    private static func checkMotion(_ hz: CGFloat) {
        let track = ModeTrack(width: 324)
        let x = track.center(1)
        let interval = 1 / hz
        func dragged(_ speed: CGFloat) -> LensMotion {
            var motion = LensMotion(center: x)
            motion.drag(to: x, speed: 0)
            for _ in 0..<Int(hz / 2) { motion.advance(interval) }
            for n in 1...Int(hz / 15) {
                motion.drag(to: x + speed * CGFloat(n) / hz, speed: speed)
                motion.advance(interval)
            }
            return motion
        }
        let slow = dragged(90).pose(in: track)
        var fast = dragged(1350)
        let flying = fast.pose(in: track)
        let reverse = dragged(-1350).pose(in: track)
        print("Hz", hz, "slow", slow.width, slow.height, "fast", flying.width, flying.height)
        precondition(flying.width > slow.width + 18 && flying.height < slow.height - 2)
        precondition(flying.lean > 0 && reverse.lean < 0 && abs(flying.width - reverse.width) < 0.01)
        for _ in 0..<Int(hz) { fast.advance(interval) }
        precondition(fast.settled && fast.held && fast.pose(in: track).width < slow.width)
        fast.release(to: x)
        var rebound = false
        for _ in 0..<Int(hz) {
            fast.advance(interval)
            let pose = fast.pose(in: track)
            if pose.glassX < x - 1 { rebound = true }
        }
        precondition(rebound && fast.settled && !fast.held)
        var click = LensMotion(center: x)
        click.drag(to: x, speed: 0)
        click.release(to: x)
        click.advance(0.03)
        precondition(click.pose(in: track).height < 33)
        click.advance(0.1)
        precondition(click.pose(in: track).height > 44)
    }
}
