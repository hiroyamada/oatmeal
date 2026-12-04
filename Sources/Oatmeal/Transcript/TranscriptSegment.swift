import Foundation

/// One line of the transcript. `start`/`end` are seconds since the meeting started.
struct TranscriptSegment: Identifiable, Equatable, Sendable {
    let id: UUID
    let speaker: TranscriptSpeaker
    var text: String
    var start: TimeInterval
    var end: TimeInterval
    var isFinal: Bool
}
