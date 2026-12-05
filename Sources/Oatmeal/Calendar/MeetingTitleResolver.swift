import Foundation

/// Finds the calendar event a meeting starting now belongs to, if the user opted in and allowed access.
@MainActor
struct MeetingTitleResolver {
    let settings: CalendarSettings
    let calendar: any CalendarService
    var now: @Sendable () -> Date = { Date() }

    func currentEvent() async -> CalendarEvent? {
        guard settings.useForTitles, calendar.authorization == .granted else { return nil }
        let moment = now()
        let events = await calendar.events(
            from: moment.addingTimeInterval(-CalendarEventPicker.lookBack),
            to: moment.addingTimeInterval(CalendarEventPicker.lookAhead))
        return CalendarEventPicker.pick(from: events, now: moment)
    }
}
