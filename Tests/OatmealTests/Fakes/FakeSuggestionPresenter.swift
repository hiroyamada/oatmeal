import Foundation

@testable import Oatmeal

@MainActor
final class FakeSuggestionPresenter: SuggestionPresenting {
    private(set) var shown: [StartSuggestion] = []
    private(set) var dismissed: [String] = []
    private(set) var startSuggestionsDismissed = 0

    func show(_ suggestion: StartSuggestion) { shown.append(suggestion) }
    func dismiss(identifier: String) { dismissed.append(identifier) }
    func dismissStartSuggestions() { startSuggestionsDismissed += 1 }
}
