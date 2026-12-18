@main struct ShutdownTests {
    static func main() {
        for requests in [[false], [true], [false, false], [true, false], [false, true, false], [true, true]] {
            var state = Shutdown()
            precondition(state.isRunning)
            for (i, system) in requests.enumerated() {
                precondition(state.request(fromSystem: system) == (i == 0 ? .begin : .waiting))
                precondition(!state.isRunning)
            }
            precondition(state.finished() == (requests.contains(true) ? .reply : .terminate))
            // The app's own terminate call must never ask for a second async wait.
            precondition(state.request(fromSystem: true) == .ready)
            precondition(state.request(fromSystem: false) == .ready)
        }
        print("Manual, repeated and overlapping system shutdown checks passed")
    }
}
