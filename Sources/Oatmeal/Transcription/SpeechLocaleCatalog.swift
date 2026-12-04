import Foundation
import Observation
import Speech
import os

/// The locales the on-device transcriber supports, plus the default for this Mac.
@MainActor
@Observable
final class SpeechLocaleCatalog {
    private(set) var locales: [Locale] = []
    private(set) var defaultLocale: Locale?
    private(set) var isLoaded = false

    @ObservationIgnored private let logger = Logger(category: "Transcription")

    func load() async {
        guard !isLoaded else { return }
        let supported = await SpeechTranscriber.supportedLocales
        defaultLocale = await SpeechTranscriber.supportedLocale(equivalentTo: .current)
        locales = supported.sorted { Self.displayName($0) < Self.displayName($1) }
        isLoaded = true
        let ids = Set(supported.map { $0.identifier(.bcp47) })
        logger.info("Loaded \(supported.count) speech locales (en-US: \(ids.contains("en-US")), ja-JP: \(ids.contains("ja-JP")))")
    }

    /// Returns the supported locale for a saved identifier, else the default for this Mac.
    /// Never builds a `Locale` that did not come from the speech framework (except as a last resort).
    func resolve(identifier: String?) async -> Locale {
        await load()
        if let identifier, let match = locales.first(where: { $0.identifier == identifier }) { return match }
        if let defaultLocale { return defaultLocale }
        if let fallback = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) {
            return fallback
        }
        return .current
    }

    static func displayName(_ locale: Locale) -> String {
        Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
    }
}
