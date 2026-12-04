import Foundation

/// Makes sure the speech model for a locale is installed before transcription starts.
@MainActor
protocol SpeechModelPreparing: AnyObject {
    func prepare(locale: Locale) async throws
}
