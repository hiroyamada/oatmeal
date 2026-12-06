import SwiftUI

/// The macOS Settings window: transcription engine, automation and permissions.
struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Bindable var transcription: TranscriptionSettings
    let deepgramKeychain: KeychainStore

    var body: some View {
        Form {
            AutomationSettingsSection(
                calendar: appState.calendarSettings, callDetection: appState.callDetectionSettings,
                permissions: appState.permissions, titleSettings: appState.titleSettings, titler: appState.titler)
            Section("Transcription") {
                Picker("Engine", selection: $transcription.engine) {
                    ForEach(TranscriptionEngineKind.allCases) { Text($0.title).tag($0) }
                }
                switch transcription.engine {
                case .appleSpeech:
                    Text("Runs on this Mac. Audio never leaves your computer.")
                        .font(.caption).foregroundStyle(.secondary)
                case .deepgram:
                    APIKeyField(keychain: deepgramKeychain, placeholder: "Deepgram API key")
                    Label("Cloud — audio is sent to Deepgram", systemImage: "icloud.and.arrow.up")
                        .font(.caption).foregroundStyle(.orange)
                    Text("Starting a meeting fails with an error until a key is saved. There is no silent fallback to on-device transcription.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Permissions") {
                PermissionsView(model: appState.permissions)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 560)
    }
}
