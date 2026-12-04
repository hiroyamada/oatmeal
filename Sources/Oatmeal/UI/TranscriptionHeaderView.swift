import SwiftUI

/// Language picker and speech-model status.
struct TranscriptionHeaderView: View {
    @Bindable var settings: TranscriptionSettings
    let catalog: SpeechLocaleCatalog
    let models: SpeechModelManager
    let isRecording: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Language", selection: selection) {
                    ForEach(catalog.locales, id: \.identifier) { locale in
                        Text(SpeechLocaleCatalog.displayName(locale)).tag(locale.identifier)
                    }
                }
                .frame(maxWidth: 320)
                .disabled(isRecording || !catalog.isLoaded)
                Spacer()
            }
            if settings.engine.isCloud {
                Label("Cloud — audio is sent to Deepgram", systemImage: "icloud.and.arrow.up")
                    .font(.caption).foregroundStyle(.orange)
            } else {
                modelStatus
            }
        }
    }

    private var selection: Binding<String> {
        Binding(
            get: { settings.localeIdentifier ?? catalog.defaultLocale?.identifier ?? "" },
            set: { settings.localeIdentifier = $0 })
    }

    @ViewBuilder private var modelStatus: some View {
        switch models.state {
        case .idle, .ready:
            EmptyView()
        case .checking:
            Text("Checking speech model...").font(.caption).foregroundStyle(.secondary)
        case let .downloading(fraction):
            VStack(alignment: .leading, spacing: 4) {
                Text("Downloading speech model (first run): \(Int(fraction * 100))%")
                    .font(.caption).foregroundStyle(.secondary)
                ProgressView(value: fraction)
            }
        case let .failed(message):
            Text(message).font(.caption).foregroundStyle(.red).textSelection(.enabled)
        }
    }
}
