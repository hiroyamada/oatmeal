import SwiftUI

/// Plain-text scratch pad; edits are autosaved by the document.
struct ScratchPadView: View {
    @Bindable var document: MeetingDocument

    var body: some View {
        TextEditor(text: $document.scratch)
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(8)
            .overlay(alignment: .topLeading) {
                if document.scratch.isEmpty {
                    Text("Scratch pad: jot notes here")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
            }
    }
}
