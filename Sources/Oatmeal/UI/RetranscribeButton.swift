import SwiftUI

/// Toolbar control for "Re-transcribe", with busy state and errors.
struct RetranscribeButton: View {
    let controller: RetranscriptionController
    let document: MeetingDocument
    let isRecording: Bool

    var body: some View {
        HStack {
            switch controller.state {
            case let .running(fraction):
                ProgressView(value: fraction).frame(width: 90)
                Text("Re-transcribing \(Int(fraction * 100))%").font(.caption).foregroundStyle(.secondary)
            case let .failed(message):
                Text(message).font(.caption).foregroundStyle(.red).lineLimit(1).help(message)
                Button("Dismiss") { controller.dismissError() }
                button
            case .idle:
                button
            }
        }
    }

    private var button: some View {
        Button("Re-transcribe", systemImage: "arrow.triangle.2.circlepath") {
            Task { await controller.run(on: document) }
        }
        .disabled(isRecording || controller.state.isRunning)
        .help(isRecording ? "Not available while recording" : "Transcribe the saved audio again with the selected language")
    }
}
