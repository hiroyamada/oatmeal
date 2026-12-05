import AppKit
import SwiftUI
import os

/// Owns the floating popup: one at a time, top-right under the menu bar, auto-hiding.
@MainActor
final class SuggestionPanelController: SuggestionPresenting {
    private static let margin: CGFloat = 12

    /// The user pressed the popup's primary button.
    var onAction: (@MainActor (StartSuggestion) -> Void)?

    private var panel: SuggestionPanel?
    private var current: StartSuggestion?
    private var hideTask: Task<Void, Never>?
    private let logger = Logger(category: "Suggestions")

    func show(_ suggestion: StartSuggestion) {
        hideTask?.cancel()
        current = suggestion
        let panel = self.panel ?? SuggestionPanel()
        self.panel = panel
        let view = SuggestionView(
            suggestion: suggestion,
            onAction: { [weak self] in self?.perform(suggestion) },
            onClose: { [weak self] in self?.dismiss(identifier: suggestion.identifier) })
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)
        panel.contentView = hosting
        panel.setContentSize(size)
        panel.setFrameOrigin(origin(for: size))
        panel.orderFrontRegardless()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(suggestion.autoHideAfter))
            guard !Task.isCancelled else { return }
            self?.dismiss(identifier: suggestion.identifier)
        }
    }

    func dismiss(identifier: String) {
        guard current?.identifier == identifier else { return }
        hide()
    }

    func dismissStartSuggestions() {
        guard current?.action == .startNotes else { return }
        hide()
    }

    private func perform(_ suggestion: StartSuggestion) {
        hide()
        onAction?(suggestion)
    }

    private func hide() {
        hideTask?.cancel()
        hideTask = nil
        current = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
    }

    /// Top-right of the screen that has the menu bar, below it.
    private func origin(for size: CGSize) -> NSPoint {
        let frame = (NSScreen.screens.first ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: frame.maxX - size.width - Self.margin, y: frame.maxY - size.height - Self.margin)
    }
}
