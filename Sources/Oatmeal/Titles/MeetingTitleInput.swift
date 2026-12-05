import Foundation

/// What the title generator is shown: the transcript (speaker label + text, in order), the user's own
/// scratch notes and the meeting's locale.
struct MeetingTitleInput: Equatable, Sendable {
    struct Line: Equatable, Sendable {
        var speaker: String
        var text: String
    }

    var lines: [Line]
    var scratch: String
    var localeIdentifier: String?

    init(lines: [Line], scratch: String, localeIdentifier: String?) {
        self.lines = lines
        self.scratch = scratch
        self.localeIdentifier = localeIdentifier
    }

    /// Uses final, non-empty segments only, in the given order.
    init(segments: [TranscriptSegment], scratch: String, localeIdentifier: String?) {
        let lines = segments.compactMap { segment -> Line? in
            let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard segment.isFinal, !text.isEmpty else { return nil }
            return Line(speaker: segment.speaker.label, text: text)
        }
        self.init(lines: lines, scratch: scratch, localeIdentifier: localeIdentifier)
    }

    /// True if there is anything to name the meeting after.
    var hasContent: Bool {
        !lines.isEmpty || !scratch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Fewest non-whitespace characters (transcript plus scratch) before a title is generated automatically.
    /// Short test clips otherwise get invented titles.
    static let minimumAutoTitleCharacters = 40

    /// True if there is enough text to title the meeting automatically after Stop.
    var hasEnoughForAutoTitle: Bool {
        let texts = lines.map(\.text) + [scratch]
        let count = texts.reduce(0) { $0 + $1.filter { !$0.isWhitespace }.count }
        return count >= Self.minimumAutoTitleCharacters
    }
}
