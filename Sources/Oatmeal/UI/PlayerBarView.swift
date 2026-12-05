import SwiftUI

/// Play/pause, scrubber, speed and per-side mute/solo for a past meeting's audio.
struct PlayerBarView: View {
    let player: MeetingPlayer

    var body: some View {
        HStack(spacing: 12) {
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                player.togglePlayPause()
            }
            .labelStyle(.iconOnly)
            .keyboardShortcut(.space, modifiers: [])
            Text(Self.format(player.currentTime - player.startTime)).monospacedDigit().font(.caption)
            Slider(value: scrubber, in: player.startTime...max(player.endTime, player.startTime + 0.1))
            Text(Self.format(player.duration)).monospacedDigit().font(.caption).foregroundStyle(.secondary)
            Picker("Speed", selection: speed) {
                ForEach(MeetingPlayer.speeds, id: \.self) { Text(Self.speedLabel($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 120)
            ForEach(player.availableStreams, id: \.self) { kind in
                sideControls(kind)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var scrubber: Binding<Double> {
        Binding(get: { player.currentTime }, set: { player.seek(to: $0) })
    }

    private var speed: Binding<Float> {
        Binding(get: { player.speed }, set: { player.setSpeed($0) })
    }

    private func sideControls(_ kind: AudioStreamKind) -> some View {
        HStack(spacing: 4) {
            Text(kind == .me ? "Me" : "Them").font(.caption.weight(.semibold))
            Toggle("Mute", isOn: Binding(get: { player.mix.muted.contains(kind) }, set: { _ in player.toggleMute(kind) }))
                .toggleStyle(.button)
                .help("Mute")
            Toggle("Solo", isOn: Binding(get: { player.mix.solo == kind }, set: { _ in player.toggleSolo(kind) }))
                .toggleStyle(.button)
                .help("Solo")
        }
        .controlSize(.small)
    }

    private static func speedLabel(_ value: Float) -> String {
        value == value.rounded() ? "\(Int(value))×" : "\(value)×"
    }

    private static func format(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
