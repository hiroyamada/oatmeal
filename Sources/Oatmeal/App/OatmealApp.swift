import SwiftUI

struct OatmealApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView()
                .environment(appState)
        } label: {
            MenuBarLabel(appState: appState)
        }

        Window(AppInfo.name, id: MeetingWindow.id) {
            MeetingWindowView()
                .environment(appState)
        }
        .defaultLaunchBehavior(.suppressed)
        .commands {
            CommandGroup(after: .pasteboard) {
                Divider()
                Button("Move to Trash") {
                    if let id = appState.library.selection { appState.library.moveToTrash(id: id) }
                }
                .disabled(appState.library.selection.map { !appState.library.canMoveToTrash(id: $0) } ?? true)
            }
        }

        Settings {
            SettingsView(
                transcription: appState.transcriptionSettings,
                deepgramKeychain: KeychainStore(account: KeychainStore.deepgramAccount))
                .environment(appState)
        }
    }
}
