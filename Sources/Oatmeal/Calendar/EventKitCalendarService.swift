import EventKit
import Foundation
import os

/// `CalendarService` backed by EventKit.
actor EventKitCalendarService: CalendarService {
    private let store = EKEventStore()
    private let logger = Logger(category: "Calendar")

    nonisolated var authorization: PermissionStatus {
        PermissionStatus(EKEventStore.authorizationStatus(for: .event))
    }

    func requestAccess() async -> Bool {
        do {
            let granted = try await store.requestFullAccessToEvents()
            logger.info("Calendar access granted: \(granted)")
            return granted
        } catch {
            logger.error("Calendar access request failed: \(error.localizedDescription)")
            return false
        }
    }

    func events(from start: Date, to end: Date) async -> [CalendarEvent] {
        guard authorization == .granted else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).compactMap(Self.map)
    }

    private static func map(_ event: EKEvent) -> CalendarEvent? {
        guard let start = event.startDate, let end = event.endDate else { return nil }
        if event.status == .canceled { return nil }
        let others = (event.attendees ?? []).filter { !$0.isCurrentUser && $0.participantRole != .nonParticipant }
        let names = others.compactMap { participant -> String? in
            let name = participant.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return name.isEmpty ? nil : name
        }
        let hasLink = VideoLinkDetector.containsVideoLink([event.location, event.notes, event.url?.absoluteString])
        let key = event.eventIdentifier ?? UUID().uuidString
        return CalendarEvent(
            id: "\(key)|\(Int(start.timeIntervalSince1970))", title: event.title ?? "", start: start, end: end,
            isAllDay: event.isAllDay, attendees: names, hasVideoLink: hasLink)
    }
}
