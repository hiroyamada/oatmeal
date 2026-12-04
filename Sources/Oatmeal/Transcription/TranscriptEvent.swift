import Foundation

/// One result from a transcription engine. Times are seconds on the engine's own stream
/// timeline (0 = first audio fed); the pipeline shifts them onto the meeting clock.
struct TranscriptEvent: Sendable, Equatable {
    let text: String
    /// False for a volatile (still changing) hypothesis, true once the engine has committed to it.
    let isFinal: Bool
    let start: TimeInterval
    let end: TimeInterval

    func shifted(by offset: TimeInterval) -> TranscriptEvent {
        TranscriptEvent(text: text, isFinal: isFinal, start: start + offset, end: end + offset)
    }
}
