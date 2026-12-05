import SwiftUI

/// Read-only transcript of a finished meeting. With a player, the current line is highlighted and
/// clicking a line seeks to it.
struct SavedTranscriptView: View {
    let segments: [TranscriptSegment]
    var player: MeetingPlayer?

    var body: some View {
        if segments.isEmpty {
            ContentUnavailableView("No transcript", systemImage: "text.bubble")
        } else {
            let currentID = player.flatMap { $0.isReady ? CurrentSegment.id(in: segments, at: $0.currentTime) : nil }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(segments) { segment in
                            Button {
                                player?.seekAndPlay(to: segment.start)
                            } label: {
                                TranscriptLineView(segment: segment, isCurrent: segment.id == currentID)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(segment.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: currentID) {
                    if let currentID, player?.isPlaying == true {
                        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(currentID, anchor: .center) }
                    }
                }
            }
        }
    }
}
