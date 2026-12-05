import Foundation

/// One line of `transcript.jsonl`. Field names are a stable file format; do not rename them.
struct StoredSegment: Codable, Equatable, Sendable {
    let id: UUID
    let speaker: String
    let text: String
    let start: TimeInterval
    let end: TimeInterval

    init(_ segment: TranscriptSegment) {
        id = segment.id
        speaker = segment.speaker.storageKey
        text = segment.text
        start = segment.start
        end = segment.end
    }

    /// Stored segments are always final. Unknown speaker keys decode as `.them`.
    var segment: TranscriptSegment {
        TranscriptSegment(
            id: id, speaker: TranscriptSpeaker(storageKey: speaker) ?? .them, text: text, start: start, end: end,
            isFinal: true)
    }
}
