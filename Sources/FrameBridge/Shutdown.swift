// Menu and system requests can overlap while the capture stream and card
// are being released. AppDelegate owns this state on the main actor.
struct Shutdown {
    enum Request { case begin, waiting, ready }
    enum Completion { case terminate, reply }

    private enum State { case running, manual, system, finished }
    private var state: State = .running
    var isRunning: Bool { state == .running }

    mutating func request(fromSystem: Bool) -> Request {
        switch state {
        case .running:
            state = fromSystem ? .system : .manual
            return .begin
        case .manual, .system:
            if fromSystem { state = .system }
            return .waiting
        case .finished:
            return .ready
        }
    }

    mutating func finished() -> Completion {
        precondition(state == .manual || state == .system)
        let reply = state == .system
        state = .finished
        return reply ? .reply : .terminate
    }
}
