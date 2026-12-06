import AppKit
import SwiftUI

/// The menu bar item's label. It is always alive, so it also opens the meeting window when the app
/// asks for it (for example after a popup button is clicked).
struct MenuBarLabel: View {
    let appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        MenuBarIcon(isRecording: appState.isRecording)
            .onChange(of: appState.windowRequests) {
                openWindow(id: MeetingWindow.id)
                NSApp.activate()
            }
    }
}
