import Foundation

/// Builds the engine the user chose in Settings. The choice is read from UserDefaults at the moment of use
/// (thread-safe), so a change applies to the next meeting or re-transcription.
///
/// `@unchecked Sendable`: `UserDefaults` is documented thread-safe but not annotated `Sendable`.
struct TranscriptionEngineFactory: @unchecked Sendable {
    let defaults: UserDefaults
    let apiKey: @Sendable () throws -> String?

    init(defaults: UserDefaults = .standard, apiKey: @escaping @Sendable () throws -> String?) {
        self.defaults = defaults
        self.apiKey = apiKey
    }

    /// Reads the Deepgram key from the Keychain.
    static func keychainBacked(defaults: UserDefaults = .standard) -> TranscriptionEngineFactory {
        let keychain = KeychainStore(account: KeychainStore.deepgramAccount)
        return TranscriptionEngineFactory(defaults: defaults, apiKey: { try keychain.get() })
    }

    var kind: TranscriptionEngineKind { TranscriptionSettings.storedEngine(in: defaults) }
    var engineName: String { kind.engineName }

    /// Throws before any audio is captured if the chosen engine cannot run (Deepgram without a saved key).
    /// Never falls back to another engine.
    func validate() throws {
        guard kind == .deepgram else { return }
        guard let key = try apiKey()?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else {
            throw TranscriptionError.missingAPIKey
        }
    }

    func makeEngine() -> any TranscriptionEngine {
        switch kind {
        case .appleSpeech: return AppleSpeechEngine()
        case .deepgram: return DeepgramEngine(apiKey: apiKey)
        }
    }
}
