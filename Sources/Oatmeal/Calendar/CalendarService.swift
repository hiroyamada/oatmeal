import Foundation

/// Read access to the user's calendar. The EventKit implementation is the only real one.
protocol CalendarService: Sendable {
    var authorization: PermissionStatus { get }
    /// Asks for full calendar access; returns whether it was granted. Only call after the user opted in.
    func requestAccess() async -> Bool
    /// Events overlapping the range. Empty without access.
    func events(from start: Date, to end: Date) async -> [CalendarEvent]
}
