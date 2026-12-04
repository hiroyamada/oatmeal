import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct TranscriptionEngineFactoryTests {
    private func defaults() throws -> UserDefaults {
        let name = "oatmeal.tests.\(UUID().uuidString)"
        return try #require(UserDefaults(suiteName: name))
    }

    private func factory(_ defaults: UserDefaults, key: String?) -> TranscriptionEngineFactory {
        TranscriptionEngineFactory(defaults: defaults, apiKey: { key })
    }

    @Test func defaultsToAppleSpeech() throws {
        let defaults = try defaults()
        let factory = factory(defaults, key: nil)
        #expect(factory.kind == .appleSpeech)
        #expect(factory.engineName == "AppleSpeech")
        #expect(factory.makeEngine() is AppleSpeechEngine)
        #expect(throws: Never.self) { try factory.validate() }
    }

    @Test func settingChoosesDeepgram() throws {
        let defaults = try defaults()
        let settings = TranscriptionSettings(defaults: defaults)
        settings.engine = .deepgram
        let factory = factory(defaults, key: "k")
        #expect(factory.kind == .deepgram)
        #expect(factory.engineName == "Deepgram (nova-3)")
        #expect(factory.makeEngine() is DeepgramEngine)
        #expect(throws: Never.self) { try factory.validate() }
    }

    @Test func missingKeyIsAnErrorNotAFallback() throws {
        let defaults = try defaults()
        TranscriptionSettings(defaults: defaults).engine = .deepgram
        for key in [nil, "", "   "] as [String?] {
            let factory = factory(defaults, key: key)
            #expect(throws: TranscriptionError.self) { try factory.validate() }
            #expect(factory.kind == .deepgram)
        }
    }

    @Test func preparerReportsMissingKeyWithoutTouchingTheModel() async throws {
        final class Spy: SpeechModelPreparing {
            var calls = 0
            func prepare(locale: Locale) async throws { calls += 1 }
        }
        let defaults = try defaults()
        let spy = Spy()
        TranscriptionSettings(defaults: defaults).engine = .deepgram
        let preparer = EngineAwareModelPreparer(factory: factory(defaults, key: nil), models: spy)
        await #expect(throws: TranscriptionError.self) { try await preparer.prepare(locale: Locale(identifier: "en-US")) }

        TranscriptionSettings(defaults: defaults).engine = .appleSpeech
        try await preparer.prepare(locale: Locale(identifier: "en-US"))
        #expect(spy.calls == 1)
    }

    @Test func deepgramEngineStartThrowsWithoutKey() async {
        let engine = DeepgramEngine(apiKey: { nil })
        await #expect(throws: TranscriptionError.self) { _ = try await engine.start(locale: Locale(identifier: "en-US")) }
    }

    @Test func handshakeMessagesAreReadable() {
        #expect(DeepgramEngine.handshakeMessage(status: 401, detail: "x").contains("API key was rejected"))
        #expect(DeepgramEngine.handshakeMessage(status: 400, detail: "x").contains("language"))
        #expect(DeepgramEngine.handshakeMessage(status: nil, detail: "offline").contains("offline"))
    }
}
