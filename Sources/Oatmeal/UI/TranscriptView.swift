import SwiftUI

/// Live transcript pane: auto-scrolling lines from the store.
struct TranscriptView: View {
    let store: TranscriptStore

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(store.segments) { segment in
                        TranscriptLineView(segment: segment).id(segment.id)
                    }
                }
                .padding()
            }
            .onChange(of: store.segments) {
                if let last = store.segments.last {
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }
}
