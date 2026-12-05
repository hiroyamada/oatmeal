import Foundation

/// Shows the floating "meeting detected" popup. The real implementation is `SuggestionPanelController`.
@MainActor
protocol SuggestionPresenting: AnyObject {
    /// Shows the suggestion, replacing any popup that is already visible.
    func show(_ suggestion: StartSuggestion)
    /// Hides the popup if it is the one with this identifier.
    func dismiss(identifier: String)
    /// Hides the popup if it offers to start notes (recording began, so the offer is moot).
    func dismissStartSuggestions()
}
