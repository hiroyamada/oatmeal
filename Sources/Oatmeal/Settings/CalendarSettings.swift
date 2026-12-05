import Foundation
import Observation

/// Calendar opt-ins, persisted in UserDefaults. Both default to off: calendar access is only requested
/// when the user turns one on.
@MainActor
@Observable
final class CalendarSettings {
    static let useForTitlesKey = "calendar.useForTitles"
    static let suggestStartsKey = "calendar.suggestStarts"

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Name meetings after the calendar event happening now.
    var useForTitles: Bool {
        get {
            access(keyPath: \.useForTitles)
            return defaults.bool(forKey: Self.useForTitlesKey)
        }
        set {
            withMutation(keyPath: \.useForTitles) { defaults.set(newValue, forKey: Self.useForTitlesKey) }
        }
    }

    /// Notify when a calendar event with a video link or attendees is about to start.
    var suggestStarts: Bool {
        get {
            access(keyPath: \.suggestStarts)
            return defaults.bool(forKey: Self.suggestStartsKey)
        }
        set {
            withMutation(keyPath: \.suggestStarts) { defaults.set(newValue, forKey: Self.suggestStartsKey) }
        }
    }

    /// Whether anything needs calendar access.
    var needsCalendar: Bool { useForTitles || suggestStarts }
}
