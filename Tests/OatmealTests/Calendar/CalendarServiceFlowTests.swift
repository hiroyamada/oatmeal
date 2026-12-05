import Foundation
import Testing

@testable import Oatmeal

final class FakeCalendarService: CalendarService, @unchecked Sendable {
    var authorization: PermissionStatus = .granted
    var events: [CalendarEvent] = []
    func requestAccess() async -> Bool { authorization == .granted }
    func events(from start: Date, to end: Date) async -> [CalendarEvent] {
        events.filter { $0.start >= start && $0.start <= end }
    }
}

@MainActor
struct CalendarServiceFlowTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func settings(titles: Bool = false, suggest: Bool = false) throws -> CalendarSettings {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = CalendarSettings(defaults: defaults)
        settings.useForTitles = titles
        settings.suggestStarts = suggest
        return settings
    }

    private func event(offset: TimeInterval, id: String = "e1") -> CalendarEvent {
        let start = now.addingTimeInterval(offset)
        return CalendarEvent(
            id: id, title: "Design review", start: start, end: start.addingTimeInterval(1800), isAllDay: false,
            attendees: ["Ana"], hasVideoLink: false)
    }

    @Test func settingsDefaultOffAndPersist() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = CalendarSettings(defaults: defaults)
        #expect(!settings.useForTitles && !settings.suggestStarts && !settings.needsCalendar)
        settings.suggestStarts = true
        #expect(CalendarSettings(defaults: defaults).suggestStarts)
        #expect(settings.needsCalendar)
    }

    @Test func resolverReturnsEventOnlyWhenOptedInAndAuthorized() async throws {
        let service = FakeCalendarService()
        service.events = [event(offset: -120)]
        let now = now
        var resolver = MeetingTitleResolver(settings: try settings(titles: false), calendar: service, now: { now })
        #expect(await resolver.currentEvent() == nil)
        resolver = MeetingTitleResolver(settings: try settings(titles: true), calendar: service, now: { now })
        #expect(await resolver.currentEvent()?.title == "Design review")
        service.authorization = .denied
        #expect(await resolver.currentEvent() == nil)
    }

    @Test func suggesterPostsOncePerEvent() async throws {
        let service = FakeCalendarService()
        service.events = [event(offset: 30)]
        let presenter = FakeSuggestionPresenter()
        let now = now
        let suggester = StartSuggester(
            settings: try settings(suggest: true), calendar: service, presenter: presenter, isRecording: { false },
            now: { now })
        await suggester.tick()
        await suggester.tick()
        #expect(presenter.shown.count == 1)
        #expect(presenter.shown.first?.title == "Start notes for Design review?")
    }

    @Test func suggesterStaysQuietWhenOffRecordingOrUnauthorized() async throws {
        let service = FakeCalendarService()
        service.events = [event(offset: 0)]
        let presenter = FakeSuggestionPresenter()
        let now = now
        let off = StartSuggester(
            settings: try settings(suggest: false), calendar: service, presenter: presenter, isRecording: { false },
            now: { now })
        await off.tick()
        let recording = StartSuggester(
            settings: try settings(suggest: true), calendar: service, presenter: presenter, isRecording: { true },
            now: { now })
        await recording.tick()
        service.authorization = .notDetermined
        let unauthorized = StartSuggester(
            settings: try settings(suggest: true), calendar: service, presenter: presenter, isRecording: { false },
            now: { now })
        await unauthorized.tick()
        #expect(presenter.shown.isEmpty)
    }
}
