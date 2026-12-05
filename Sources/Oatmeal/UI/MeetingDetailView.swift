import SwiftUI

/// One meeting: editable title, scratch pad on the left, transcript on the right.
struct MeetingDetailView: View {
    @Bindable var document: MeetingDocument
    let store: TranscriptStore
    let capture: CaptureController
    @Bindable var debugSettings: DebugSettings
    let retranscription: RetranscriptionController
    let isRecording: Bool
    let titler: MeetingTitler
    @State private var showDebug = false
    @State private var player: MeetingPlayer?

    private var hasAudio: Bool { !document.isLive && !MeetingFiles.availableAudio(in: document.folder).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Title", text: $document.title)
                    .textFieldStyle(.plain)
                    .font(.title2.weight(.semibold))
                if canSuggestTitle { suggestTitleButton }
                Spacer()
                Text(document.meta.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding()
            Divider()
            workspace
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let player, player.isReady {
                Divider()
                PlayerBarView(player: player)
            } else if let message = player?.loadError {
                Text(message).font(.caption).foregroundStyle(.red).padding(8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task(id: document.isLive) {
            guard hasAudio, player == nil else { return }
            let loaded = MeetingPlayer(folder: document.folder, offsets: document.meta.streamOffsets)
            await loaded.load()
            player = loaded
        }
        .onDisappear { player?.pause() }
        .toolbar {
            if hasAudio {
                ToolbarItem {
                    RetranscribeButton(controller: retranscription, document: document, isRecording: isRecording)
                }
            }
            ToolbarItem {
                Button("Audio debug", systemImage: "waveform") { showDebug = true }
            }
        }
        .sheet(isPresented: $showDebug) {
            VStack(alignment: .trailing) {
                DebugAudioView(capture: capture, settings: debugSettings)
                Button("Done") { showDebug = false }.keyboardShortcut(.defaultAction)
            }
            .padding()
            .frame(minWidth: 420)
        }
    }

    private var titleInput: MeetingTitleInput {
        MeetingTitleInput(
            segments: document.segments, scratch: document.scratch, localeIdentifier: document.meta.localeIdentifier)
    }

    private var canSuggestTitle: Bool { !document.isLive && titleInput.hasContent }

    @ViewBuilder
    private var suggestTitleButton: some View {
        if titler.running.contains(document.id) {
            ProgressView().controlSize(.small).help("Writing a title")
        } else {
            let reason = titler.availability.explanation
            Button("Suggest title", systemImage: "sparkles") {
                let input = titleInput
                let id = document.id
                Task { await titler.suggestTitle(meetingID: id, input: input) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .disabled(reason != nil)
            .help(reason ?? "Suggest a title with Apple Intelligence")
            .task { await titler.refreshAvailability() }
        }
    }

    private var workspace: some View {
        HSplitView {
            ScratchPadView(document: document)
                .frame(minWidth: 220)
            Group {
                if document.isLive {
                    TranscriptView(store: store)
                } else {
                    SavedTranscriptView(segments: document.segments, player: player)
                }
            }
            .frame(minWidth: 260)
        }
    }
}
