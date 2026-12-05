import SwiftUI

/// Meeting list with the recording controls and language picker underneath.
struct MeetingSidebarView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var library = appState.library
        List(selection: $library.selection) {
            ForEach(library.summaries) { summary in
                row(summary).tag(summary.id)
                    .contextMenu {
                        if library.canMoveToTrash(id: summary.id) {
                            Button("Move to Trash", systemImage: "trash") { library.moveToTrash(id: summary.id) }
                        }
                    }
            }
        }
        .onDeleteCommand {
            if let id = library.selection { library.moveToTrash(id: id) }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Button(appState.isRecording ? "Stop" : "Start", systemImage: appState.isRecording ? "stop.circle" : "record.circle") {
                    if appState.isRecording { appState.stop() } else { appState.start() }
                }
                TranscriptionHeaderView(
                    settings: appState.transcriptionSettings, catalog: appState.localeCatalog, models: appState.models,
                    isRecording: appState.isRecording)
                AudioRetentionPickerView(settings: appState.audioSettings, isRecording: appState.isRecording)
                if let error = appState.storageError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
            }
            .padding()
            .background(.bar)
        }
        .task { await appState.localeCatalog.load() }
    }

    private func row(_ summary: MeetingSummary) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.library.title(for: summary)).lineLimit(1)
                Text(summary.meta.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if appState.library.isLive(summary) {
                Image(systemName: "record.circle.fill").foregroundStyle(.red)
            }
        }
    }
}
