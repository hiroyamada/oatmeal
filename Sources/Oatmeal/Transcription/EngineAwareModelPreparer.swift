import Foundation

/// Prepares whatever the chosen engine needs before transcription: the on-device model download for
/// Apple Speech, or a check that the Deepgram key exists (no download).
@MainActor
final class EngineAwareModelPreparer: SpeechModelPreparing {
    private let factory: TranscriptionEngineFactory
    private let models: any SpeechModelPreparing

    init(factory: TranscriptionEngineFactory, models: any SpeechModelPreparing) {
        self.factory = factory
        self.models = models
    }

    func prepare(locale: Locale) async throws {
        try factory.validate()
        if factory.kind == .appleSpeech { try await models.prepare(locale: locale) }
    }
}
