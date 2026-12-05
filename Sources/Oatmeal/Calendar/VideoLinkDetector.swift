import Foundation

/// Finds video-call links (Zoom, Meet, Teams, ...) in free text such as an event's location or notes.
enum VideoLinkDetector {
    private static let hosts = [
        "zoom.us", "zoomgov.com", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com",
        "whereby.com", "around.co", "facetime.apple.com", "gotomeeting.com", "bluejeans.com", "meet.jit.si",
    ]

    private static let pattern: String = {
        let alternatives = hosts.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        return "https?://([a-z0-9-]+\\.)*(\(alternatives))([/:?#]|$|\\s)"
    }()

    static func containsVideoLink(_ texts: [String?]) -> Bool {
        texts.contains { text in
            guard let text, !text.isEmpty else { return false }
            return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }
}
