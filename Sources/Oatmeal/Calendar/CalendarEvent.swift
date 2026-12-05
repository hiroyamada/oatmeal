import Foundation

/// The parts of a calendar event the app cares about. Titles and attendee names are private:
/// never log them at `.default` level or above.
struct CalendarEvent: Equatable, Sendable, Identifiable {
    /// Identifies this occurrence (recurring events share an `eventIdentifier`, so the start is part of it).
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    /// Names of attendees other than the user.
    let attendees: [String]
    let hasVideoLink: Bool

    var hasOtherAttendees: Bool { !attendees.isEmpty }
    /// Events that look like calls rather than blocks of focus time.
    var looksLikeCall: Bool { hasOtherAttendees || hasVideoLink }
}
