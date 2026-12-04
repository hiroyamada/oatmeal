import SwiftUI

/// One transcript line: speaker label, then text (grey while volatile, primary once final).
struct TranscriptLineView: View {
    let segment: TranscriptSegment
    var isCurrent = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(segment.speaker.label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(segment.speaker == .me ? Color.accentColor : Color.orange)
                .frame(width: 44, alignment: .leading)
            Text(segment.text)
                .foregroundStyle(segment.isFinal ? Color.primary : Color.secondary)
                .textSelection(.enabled)
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isCurrent ? Color.accentColor.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
    }
}
