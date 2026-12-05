import Foundation
import NaturalLanguage

/// Builds the instructions and prompt for the title model. Pure, so it is unit-tested. The model's context
/// window is small (about 4096 tokens), so the prompt is bounded by a character budget.
enum MeetingTitlePrompt {
    static let instructions =
        "You write a short, specific meeting title (about 3-7 words) naming the main topic. "
        + "Reply with the title only. No quotes, no trailing punctuation, "
        + "and do not use the word 'Meeting' unless it is the topic. "
        + "Use only topics that are actually discussed."

    static let totalBudget = 6000
    static let scratchBudget = 1500
    static let maxLineLength = 400
    private static let omission = "[...]"
    private static let scratchHeader = "Notes typed by the user:"
    private static let transcriptHeader = "Transcript:"

    static func prompt(for input: MeetingTitleInput, budget: Int = totalBudget) -> String {
        var sections: [String] = []
        let languageLine = "Write the title in \(languageName(for: input))."
        var remaining = budget - languageLine.count - 2
        let scratch = collapse(input.scratch)
        if !scratch.isEmpty {
            let capped = String(scratch.prefix(min(scratchBudget, max(0, budget / 2))))
            sections.append("\(scratchHeader)\n\(capped)")
            remaining -= capped.count + scratchHeader.count + 2
        }
        let lines = input.lines.compactMap { line -> String? in
            let text = collapse(line.text)
            guard !text.isEmpty else { return nil }
            return cap("\(line.speaker): \(text)", to: maxLineLength)
        }
        remaining -= transcriptHeader.count + 2
        let excerpt = select(lines, budget: remaining)
        if !excerpt.isEmpty { sections.append("\(transcriptHeader)\n\(excerpt.joined(separator: "\n"))") }
        sections.append(languageLine)
        return sections.joined(separator: "\n\n")
    }

    /// The meeting's language, named in English ("English", "Japanese"): from its locale, else detected from the text.
    static func languageName(for input: MeetingTitleInput) -> String {
        var code = input.localeIdentifier.flatMap { Locale(identifier: $0).language.languageCode?.identifier }
        if code == nil {
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(input.lines.map(\.text).joined(separator: " ") + " " + input.scratch)
            code = recognizer.dominantLanguage?.rawValue
        }
        return code.flatMap { Locale(identifier: "en").localizedString(forLanguageCode: $0) } ?? "English"
    }

    /// The whole transcript if it fits; otherwise the start of the meeting (70% of the budget) plus a slice
    /// from the middle of the rest, separated by an omission marker.
    static func select(_ lines: [String], budget: Int) -> [String] {
        guard budget > 0, !lines.isEmpty else { return [] }
        if size(of: lines[...]) <= budget { return lines }
        var head: [String] = []
        var used = 0
        for line in lines {
            let cost = line.count + 1
            guard used + cost <= budget * 7 / 10 else { break }
            head.append(line)
            used += cost
        }
        let rest = lines[head.count...]
        let middleBudget = budget - used - omission.count - 1
        var middle: [String] = []
        var middleUsed = 0
        for line in rest.dropFirst(rest.count / 2) {
            let cost = line.count + 1
            guard middleUsed + cost <= middleBudget else { break }
            middle.append(line)
            middleUsed += cost
        }
        return middle.isEmpty ? head : head + [omission] + middle
    }

    private static func size(of lines: ArraySlice<String>) -> Int {
        lines.reduce(0) { $0 + $1.count + 1 } - 1
    }

    private static func collapse(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func cap(_ text: String, to length: Int) -> String {
        text.count <= length ? text : String(text.prefix(length - 1)) + "…"
    }
}
