import AppKit
import SwiftUI

/// Debug panel: live Me / Them level meters and the WAV dump option.
struct DebugAudioView: View {
    let capture: CaptureController
    @Bindable var settings: DebugSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            meterRow("Me", level: capture.meLevel)
            meterRow("Them", level: capture.themLevel)

            Divider()

            Toggle("Write each stream to a WAV file (debug)", isOn: $settings.writeWAV)

            if let folder = capture.debugRecordingFolder {
                HStack {
                    Text(folder.path)
                        .font(.caption)
                        .textSelection(.enabled)
                        .lineLimit(2)
                    Spacer()
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([folder])
                    }
                }
            }

            if let error = capture.lastError {
                Text(error)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }
        }
        .padding()
        .frame(minWidth: 480, minHeight: 320, alignment: .topLeading)
    }

    private func meterRow(_ title: String, level: Float) -> some View {
        HStack {
            Text(title).frame(width: 50, alignment: .leading)
            LevelMeterView(levelDB: level)
            Text(String(format: "%.0f dB", level))
                .monospacedDigit()
                .frame(width: 60, alignment: .trailing)
        }
    }
}
