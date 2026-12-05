import Foundation

/// Cleans up the model's reply into a usable title. Pure, so it is unit-tested.
enum MeetingTitleSanitizer {
    static let maxLength = 80

    private static let leadingJunk = CharacterSet(charactersIn: "#*_`\"'“”‘’「」『』«»•-").union(.whitespacesAndNewlines)
    private static let trailingJunk = CharacterSet(charactersIn: "*_`\"'“”‘’「」『』«»")
        .union(.whitespacesAndNewlines)
    private static let trailingPunctuation = CharacterSet(charactersIn: ".。!！?？,，;；:：、…")

    /// Returns nil if nothing usable is left or the result equals the default title (case-insensitive).
    static func sanitize(_ raw: String, defaultTitle: String = MeetingFolderName.defaultTitle) -> String? {
        guard let firstLine = raw.split(whereSeparator: \.isNewline)
            .first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { return nil }
        var title = String(firstLine)
        // Each pass peels one layer (markdown, "Title:" prefix, quotes, punctuation); stop when stable.
        for _ in 0..<6 {
            let before = title
            title = trim(title, leading: leadingJunk, trailing: [])
            title = removeTitlePrefix(from: title)
            title = trim(title, leading: [], trailing: trailingJunk.union(trailingPunctuation))
            if title == before { break }
        }
        title = title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        title = capAtWordBoundary(title)
        guard !title.isEmpty, title.caseInsensitiveCompare(defaultTitle) != .orderedSame else { return nil }
        return title
    }

    private static func removeTitlePrefix(from text: String) -> String {
        let lower = text.lowercased()
        for prefix in ["title:", "title："] where lower.hasPrefix(prefix) {
            return String(text.dropFirst(prefix.count))
        }
        return text
    }

    private static func trim(_ text: String, leading: CharacterSet, trailing: CharacterSet) -> String {
        var scalars = Substring(text).unicodeScalars
        while let first = scalars.first, leading.contains(first) { scalars.removeFirst() }
        while let last = scalars.last, trailing.contains(last) { scalars.removeLast() }
        return String(scalars)
    }

    private static func capAtWordBoundary(_ text: String) -> String {
        guard text.count > maxLength else { return text }
        var cut = String(text.prefix(maxLength))
        let nextIsBoundary = text[text.index(text.startIndex, offsetBy: maxLength)].isWhitespace
        if !nextIsBoundary, let space = cut.lastIndex(of: " ") { cut = String(cut[..<space]) }
        return trim(cut, leading: [], trailing: trailingJunk.union(trailingPunctuation))
    }
}
