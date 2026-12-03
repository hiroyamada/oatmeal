import AppKit
import SwiftUI

/// Permission statuses with buttons to request each one or open System Settings. Used in onboarding
/// and in the Settings window.
struct PermissionsView: View {
    let model: PermissionsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PermissionRow(
                title: "Microphone", detail: "Records your side of the conversation.", status: model.microphone
            ) {
                switch model.microphone {
                case .granted: EmptyView()
                case .notDetermined: Button("Allow") { Task { await model.requestMicrophone() } }
                case .denied: settingsButton(.microphone)
                }
            }
            PermissionRow(
                title: "System audio",
                detail: "Captures the other participants. macOS asks the first time you start recording; "
                    + "there is no way to ask earlier. If you said no, turn it on in System Settings.",
                status: nil
            ) {
                settingsButton(.audioCapture)
            }
            speechModelRow
            PermissionRow(
                title: "Calendar (optional)",
                detail: "Names meetings after the event happening now. Asked when you turn on calendar features in Settings.",
                status: model.calendar
            ) {
                switch model.calendar {
                case .granted: EmptyView()
                case .notDetermined: Button("Allow") { Task { await model.requestCalendar() } }
                case .denied: settingsButton(.calendars)
                }
            }
        }
        .task { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.refresh() }
        }
    }

    @ViewBuilder private var speechModelRow: some View {
        PermissionRow(
            title: "Speech model",
            detail: "On-device transcription needs a one-time language model download (not needed for Deepgram).",
            status: speechStatus
        ) {
            switch model.models.state {
            case .idle, .failed:
                Button("Download") { Task { await model.prepareSpeechModel() } }
            case .checking:
                ProgressView().controlSize(.small)
            case .downloading(let fraction):
                ProgressView(value: fraction).frame(width: 80)
            case .ready:
                EmptyView()
            }
        }
        if case .failed(let message) = model.models.state {
            Text(message).font(.caption).foregroundStyle(.red)
        }
    }

    private var speechStatus: PermissionStatus {
        switch model.models.state {
        case .ready: return .granted
        case .failed: return .denied
        default: return .notDetermined
        }
    }

    private func settingsButton(_ pane: SystemSettingsPane, title: String = "Open System Settings") -> some View {
        Button(title) { pane.open() }
    }
}
