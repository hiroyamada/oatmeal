import SwiftUI

/// Settings for calendar naming, start suggestions and call detection.
struct AutomationSettingsSection: View {
    @Bindable var calendar: CalendarSettings
    @Bindable var callDetection: CallDetectionSettings
    let permissions: PermissionsModel
    @Bindable var titleSettings: MeetingTitleSettings
    let titler: MeetingTitler

    var body: some View {
        Section("Meetings") {
            Toggle("Use Calendar to name meetings", isOn: calendarBinding(\.useForTitles))
            Toggle("Suggest starting when a calendar event begins", isOn: suggestBinding)
            if calendar.needsCalendar, permissions.calendar == .denied {
                Text("Calendar access is off. Allow it in System Settings, then reopen this window.")
                    .font(.caption).foregroundStyle(.orange)
            }
            Toggle("Offer to start when a call app uses the microphone", isOn: $callDetection.isEnabled)
            Toggle("Stop recording when the call ends", isOn: $callDetection.stopWhenCallEnds)
            Text(
                "A small popup near the menu bar offers to start notes; no system notifications are used. "
                    + "Stopping applies only to recordings that began during a call. "
                    + "Calendar events are read on this Mac only and are never logged or sent anywhere.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Name meetings automatically", isOn: $titleSettings.isEnabled)
            if titleSettings.isEnabled, let reason = titler.availability.explanation {
                Text(reason).font(.caption).foregroundStyle(.orange)
            }
            Text(
                "When a meeting ends, a short title is written with Apple Intelligence on this Mac. "
                    + "Nothing leaves your computer. Meetings you or your calendar already named are left alone.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .task { await titler.refreshAvailability() }
    }

    private func calendarBinding(_ keyPath: ReferenceWritableKeyPath<CalendarSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { calendar[keyPath: keyPath] },
            set: { enabled in
                calendar[keyPath: keyPath] = enabled
                if enabled { Task { await permissions.requestCalendar() } }
            })
    }

    private var suggestBinding: Binding<Bool> {
        Binding(
            get: { calendar.suggestStarts },
            set: { enabled in
                calendar.suggestStarts = enabled
                if enabled { Task { await permissions.requestCalendar() } }
            })
    }
}
