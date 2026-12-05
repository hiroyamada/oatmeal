import SwiftUI

/// Content of the popup: title, one-line body, a primary button and a close button.
struct SuggestionView: View {
    static let width: CGFloat = 320

    let suggestion: StartSuggestion
    let onAction: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(suggestion.title).font(.headline).lineLimit(2)
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Dismiss")
                .accessibilityLabel("Dismiss")
            }
            Text(suggestion.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            Button(suggestion.actionTitle, action: onAction)
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
        }
        .padding(14)
        .frame(width: Self.width, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator))
    }
}
