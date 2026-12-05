import Foundation
import os

/// Checks the calendar once a minute and offers to start notes when a call-like event is about to begin.
@MainActor
final class StartSuggester {
    private let settings: CalendarSettings
    private let calendar: any CalendarService
    private let presenter: any SuggestionPresenting
    private let isRecording: @MainActor () -> Bool
    private let now: @Sendable () -> Date
    private let interval: Duration
    private var suggested: Set<String> = []
    private var task: Task<Void, Never>?
    private let logger = Logger(category: "Calendar")

    init(
        settings: CalendarSettings, calendar: any CalendarService, presenter: any SuggestionPresenting,
        isRecording: @escaping @MainActor () -> Bool, interval: Duration = .seconds(60),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.settings = settings
        self.calendar = calendar
        self.presenter = presenter
        self.isRecording = isRecording
        self.interval = interval
        self.now = now
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(for: self?.interval ?? .seconds(60))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// One check. Each event occurrence is suggested at most once.
    func tick() async {
        guard settings.suggestStarts, calendar.authorization == .granted, !isRecording() else { return }
        let moment = now()
        let window = CalendarEventPicker.suggestionWindow
        let events = await calendar.events(from: moment.addingTimeInterval(-window), to: moment.addingTimeInterval(window))
        guard let event = CalendarEventPicker.suggestion(from: events, now: moment),
            suggested.insert(event.id).inserted
        else { return }
        logger.info("Suggesting a start for an upcoming calendar event")
        presenter.show(.calendarEvent(id: event.id, title: event.title))
    }
}
