import Foundation

/// A popup offered to the user: start notes for a detected call or calendar event, or open the notes
/// after a call ended.
struct StartSuggestion: Equatable, Sendable {
    enum Action: Equatable, Sendable {
        case startNotes
        case openNotes
    }

    /// Re-showing the same identifier replaces the earlier popup; also used to dismiss one.
    let identifier: String
    let title: String
    let body: String
    var action: Action = .startNotes
    /// Seconds until the popup hides itself.
    var autoHideAfter: TimeInterval = 60

    var actionTitle: String {
        switch action {
        case .startNotes: return "Start notes"
        case .openNotes: return "Open notes"
        }
    }
}

extension StartSuggestion {
    /// Identifier for a call-detection popup; one per call app.
    static func callIdentifier(for app: CallApp) -> String { "call.\(app.id)" }

    static func callDetected(_ app: CallApp) -> StartSuggestion {
        StartSuggestion(identifier: callIdentifier(for: app), title: app.popupTitle, body: "\(app.name) is using your microphone.")
    }

    static func calendarEvent(id: String, title: String) -> StartSuggestion {
        StartSuggestion(identifier: "calendar.\(id)", title: "Start notes for \(title)?", body: "A calendar event is starting.")
    }

    static let callEnded = StartSuggestion(
        identifier: "call.ended", title: "Call ended — notes saved", body: "Recording stopped automatically.",
        action: .openNotes, autoHideAfter: 30)
}
