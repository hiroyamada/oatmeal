import Foundation

/// Builds and parses `yyyy-MM-dd HHmm <title>` folder names.
enum MeetingFolderName {
    static let defaultTitle = "Meeting"
    static let maxTitleLength = 60
    private static let datePattern = "yyyy-MM-dd HHmm"

    /// Makes a title safe to use in a file name: no separators or reserved characters, no leading dots.
    static func sanitize(_ title: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters).union(.newlines)
        let cleaned = title.unicodeScalars.map { forbidden.contains($0) ? " " : Character($0) }
        var result = String(cleaned).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        while result.hasPrefix(".") { result.removeFirst() }
        result = String(result.prefix(maxTitleLength)).trimmingCharacters(in: .whitespaces)
        return result.isEmpty ? defaultTitle : result
    }

    static func make(date: Date, title: String) -> String {
        "\(formatter().string(from: date)) \(sanitize(title))"
    }

    /// Returns the start date and title encoded in a folder name, or nil if it does not follow the pattern.
    static func parse(_ name: String) -> (date: Date, title: String)? {
        let prefixLength = datePattern.count
        guard name.count > prefixLength + 1 else { return nil }
        let prefix = String(name.prefix(prefixLength))
        guard let date = formatter().date(from: prefix) else { return nil }
        let rest = name.dropFirst(prefixLength)
        guard rest.first == " " else { return nil }
        return (date, String(rest.dropFirst()))
    }

    private static func formatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = datePattern
        return formatter
    }
}
