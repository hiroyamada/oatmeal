import SwiftUI

/// Sidebar control for how long meeting audio is kept.
struct AudioRetentionPickerView: View {
    @Bindable var settings: AudioSettings
    let isRecording: Bool

    var body: some View {
        Picker("Keep audio", selection: $settings.retention) {
            ForEach(AudioRetention.allCases) { Text($0.label).tag($0) }
        }
        .frame(maxWidth: 320)
        .disabled(isRecording)
    }
}
