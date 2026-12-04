import Foundation
import Observation

/// Live transcript: segments from all streams ordered by start time. Each speaker has at most one
/// volatile segment, which the next result from that speaker replaces.
@MainActor
@Observable
final class TranscriptStore {
    private(set) var segments: [TranscriptSegment] = []

    /// Called once for every segment that becomes final (never for volatile updates).
    @ObservationIgnored var onSegmentFinalized: (@MainActor (TranscriptSegment) -> Void)?

    /// Applies an engine result (already on the meeting clock) for one speaker.
    func apply(_ event: TranscriptEvent, speaker: TranscriptSpeaker) {
        var reusedID: UUID?
        if let index = segments.firstIndex(where: { $0.speaker == speaker && !$0.isFinal }) {
            reusedID = segments[index].id
            segments.remove(at: index)
        }
        let text = event.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let segment = TranscriptSegment(
            id: reusedID ?? UUID(), speaker: speaker, text: text, start: event.start, end: event.end,
            isFinal: event.isFinal)
        let position = segments.firstIndex { $0.start > segment.start } ?? segments.endIndex
        segments.insert(segment, at: position)
        if segment.isFinal { onSegmentFinalized?(segment) }
    }

    func reset() {
        segments = []
    }
}
