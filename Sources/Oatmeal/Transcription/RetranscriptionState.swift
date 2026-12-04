/// Progress of a "Re-transcribe" run.
enum RetranscriptionState: Equatable {
    case idle
    case running(fraction: Double)
    case failed(String)

    var isRunning: Bool {
        if case .running = self { return true }
        return false
    }
}
