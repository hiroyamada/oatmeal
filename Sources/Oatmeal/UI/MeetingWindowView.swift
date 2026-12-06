import AppKit
import SwiftUI

struct MeetingWindowView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        NavigationSplitView {
            MeetingSidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 340)
        } detail: {
            if let document = appState.library.document {
                MeetingDetailView(
                    document: document, store: appState.transcript, capture: appState.capture,
                    debugSettings: appState.debugSettings, retranscription: appState.retranscription,
                    isRecording: appState.isRecording, titler: appState.titler)
                    .id(document.id)
            } else {
                ContentUnavailableView(
                    "No meeting selected", systemImage: "note.text",
                    description: Text("Press Start, or pick a past meeting."))
            }
        }
        .frame(minWidth: 900, minHeight: 520)
        .toolbar {
            ToolbarItem {
                SettingsLink { Label("Settings", systemImage: "gearshape") }
                    .simultaneousGesture(TapGesture().onEnded { NSApp.activate() })
            }
        }
        .onDisappear { appState.library.flushAll() }
        .sheet(isPresented: $state.isOnboardingPresented) {
            OnboardingView(
                initial: appState.audioSettings.retention, permissions: appState.permissions,
                onContinue: { appState.completeOnboarding(retention: $0) },
                onCancel: { appState.isOnboardingPresented = false })
        }
    }
}
