import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Start") {
            appState.start()
            if appState.isOnboardingPresented {
                // The consent notice lives in the meeting window.
                openWindow(id: MeetingWindow.id)
                NSApp.activate()
            }
        }
            .disabled(appState.isRecording)
        Button("Stop") { appState.stop() }
            .disabled(!appState.isRecording)
        Divider()
        Button("Open Window") {
            openWindow(id: MeetingWindow.id)
            NSApp.activate()
        }
        SettingsLink { Text("Settings…") }
            .keyboardShortcut(",")
            .simultaneousGesture(TapGesture().onEnded { NSApp.activate() })
        Divider()
        Button("Quit") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
