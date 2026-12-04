import Foundation
import Observation

/// Transcription options, persisted in UserDefaults (not secrets).
@MainActor
@Observable
final class TranscriptionSettings {
    static let localeKey = "transcription.localeIdentifier"
    nonisolated static let engineKey = "transcription.engine"

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Identifier of a locale from `SpeechTranscriber.supportedLocales`; nil means "use the default".
    var localeIdentifier: String? {
        get {
            access(keyPath: \.localeIdentifier)
            return defaults.string(forKey: Self.localeKey)
        }
        set {
            withMutation(keyPath: \.localeIdentifier) {
                defaults.set(newValue, forKey: Self.localeKey)
            }
        }
    }

    /// The chosen engine. Cloud engines are opt-in: the default is on-device Apple Speech.
    var engine: TranscriptionEngineKind {
        get {
            access(keyPath: \.engine)
            return Self.storedEngine(in: defaults)
        }
        set { withMutation(keyPath: \.engine) { defaults.set(newValue.rawValue, forKey: Self.engineKey) } }
    }

    /// Reads the engine choice from any thread (UserDefaults is thread-safe).
    nonisolated static func storedEngine(in defaults: UserDefaults) -> TranscriptionEngineKind {
        defaults.string(forKey: engineKey).flatMap(TranscriptionEngineKind.init(rawValue:)) ?? .default
    }
}
