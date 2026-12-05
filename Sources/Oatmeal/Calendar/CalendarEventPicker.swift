import Foundation

/// Pure rules for choosing which calendar event a meeting belongs to.
enum CalendarEventPicker {
    /// An event counts as "happening now" if it started at most this long ago...
    static let lookBack: TimeInterval = 10 * 60
    /// ...or starts within this long from now.
    static let lookAhead: TimeInterval = 5 * 60
    /// A start suggestion fires within this long of the event's start (either side).
    static let suggestionWindow: TimeInterval = 60

    /// The event to name a meeting started at `now` after, if any. Skips all-day and untitled events;
    /// prefers events with other attendees or a video link, then the one starting closest to `now`.
    static func pick(from events: [CalendarEvent], now: Date) -> CalendarEvent? {
        events
            .filter { isCandidate($0) && $0.start >= now.addingTimeInterval(-lookBack) && $0.start <= now.addingTimeInterval(lookAhead) }
            .min(by: { isBetter($0, than: $1, now: now) })
    }

    /// The event to offer starting notes for: it starts within `suggestionWindow` of `now`
    /// and looks like a call (other attendees or a video link). Same ranking as `pick`.
    static func suggestion(from events: [CalendarEvent], now: Date) -> CalendarEvent? {
        events
            .filter {
                isCandidate($0) && $0.looksLikeCall && abs($0.start.timeIntervalSince(now)) <= suggestionWindow
            }
            .min(by: { isBetter($0, than: $1, now: now) })
    }

    private static func isCandidate(_ event: CalendarEvent) -> Bool {
        !event.isAllDay && !event.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isBetter(_ lhs: CalendarEvent, than rhs: CalendarEvent, now: Date) -> Bool {
        if lhs.looksLikeCall != rhs.looksLikeCall { return lhs.looksLikeCall }
        let lhsDistance = abs(lhs.start.timeIntervalSince(now))
        let rhsDistance = abs(rhs.start.timeIntervalSince(now))
        if lhsDistance != rhsDistance { return lhsDistance < rhsDistance }
        if lhs.start != rhs.start { return lhs.start < rhs.start }
        return lhs.id < rhs.id
    }
}
