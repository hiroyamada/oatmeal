import Foundation
import Testing

@testable import Oatmeal

struct CalendarEventPickerTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func event(
        _ id: String, offset: TimeInterval, title: String = "Sync", allDay: Bool = false,
        attendees: [String] = [], video: Bool = false
    ) -> CalendarEvent {
        let start = now.addingTimeInterval(offset)
        return CalendarEvent(
            id: id, title: title, start: start, end: start.addingTimeInterval(1800), isAllDay: allDay,
            attendees: attendees, hasVideoLink: video)
    }

    @Test func windowIsTenMinutesBackFiveAhead() {
        #expect(CalendarEventPicker.pick(from: [event("a", offset: -600)], now: now)?.id == "a")
        #expect(CalendarEventPicker.pick(from: [event("a", offset: -601)], now: now) == nil)
        #expect(CalendarEventPicker.pick(from: [event("a", offset: 300)], now: now)?.id == "a")
        #expect(CalendarEventPicker.pick(from: [event("a", offset: 301)], now: now) == nil)
    }

    @Test func skipsAllDayAndUntitled() {
        let events = [event("allday", offset: -60, allDay: true), event("blank", offset: 0, title: "  ")]
        #expect(CalendarEventPicker.pick(from: events, now: now) == nil)
    }

    @Test func prefersCallLikeOverCloser() {
        let events = [
            event("focus", offset: 5),
            event("withPeople", offset: -200, attendees: ["Ana"]),
            event("withLink", offset: 250, video: true),
        ]
        #expect(CalendarEventPicker.pick(from: events, now: now)?.id == "withPeople")
    }

    @Test func closestStartWinsAmongEquals() {
        let events = [event("far", offset: -400, video: true), event("near", offset: 60, video: true)]
        #expect(CalendarEventPicker.pick(from: events, now: now)?.id == "near")
        let plain = [event("far", offset: -400), event("near", offset: -30)]
        #expect(CalendarEventPicker.pick(from: plain, now: now)?.id == "near")
    }

    @Test func tiesBreakByEarlierStartThenId() {
        let events = [event("b", offset: 60, video: true), event("a", offset: -60, video: true)]
        #expect(CalendarEventPicker.pick(from: events, now: now)?.id == "a")
        let same = [event("z", offset: 0, video: true), event("y", offset: 0, video: true)]
        #expect(CalendarEventPicker.pick(from: same, now: now)?.id == "y")
    }

    @Test func suggestionNeedsCallLikeEventStartingWithinAMinute() {
        #expect(CalendarEventPicker.suggestion(from: [event("a", offset: 60, video: true)], now: now)?.id == "a")
        #expect(CalendarEventPicker.suggestion(from: [event("a", offset: -60, attendees: ["Ana"])], now: now)?.id == "a")
        #expect(CalendarEventPicker.suggestion(from: [event("a", offset: 61, video: true)], now: now) == nil)
        #expect(CalendarEventPicker.suggestion(from: [event("a", offset: -61, video: true)], now: now) == nil)
        #expect(CalendarEventPicker.suggestion(from: [event("solo", offset: 0)], now: now) == nil)
        #expect(CalendarEventPicker.suggestion(from: [event("d", offset: 0, allDay: true, video: true)], now: now) == nil)
    }

    @Test func videoLinkDetection() {
        #expect(VideoLinkDetector.containsVideoLink([nil, "Join: https://us02web.zoom.us/j/123?pwd=x"]))
        #expect(VideoLinkDetector.containsVideoLink(["https://meet.google.com/abc-defg-hij"]))
        #expect(VideoLinkDetector.containsVideoLink(["HTTPS://TEAMS.MICROSOFT.COM/l/meetup-join/x"]))
        #expect(!VideoLinkDetector.containsVideoLink(["Conference room 4", "https://example.com/zoom.us"]))
        #expect(!VideoLinkDetector.containsVideoLink([nil, ""]))
    }
}
