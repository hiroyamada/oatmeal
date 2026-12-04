import AVFAudio
import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct TranscriptionSessionTests {
    private final class ModelSpy: SpeechModelPreparing {
        var prepared: [Locale] = []
        var error: (any Error)?
        func prepare(locale: Locale) async throws {
            prepared.append(locale)
            if let error { throw error }
        }
    }

    private let start: UInt64 = 5_000_000_000
    private let locale = Locale(identifier: "en-US")

    private func chunk(atSeconds seconds: Double) -> AudioChunk {
        AudioChunk(buffer: TestSignals.sine(), hostTime: start + AVAudioTime.hostTime(forSeconds: seconds))
    }

    private func makeSession(
        store: TranscriptStore, models: ModelSpy? = nil, mic: FakeTranscriptionEngine, system: FakeTranscriptionEngine
    ) -> TranscriptionSession {
        let engines = EngineQueue([mic, system])
        let locale = locale
        let start = start
        return TranscriptionSession(
            store: store, models: models, resolveLocale: { locale }, makeEngine: { engines.next() }, now: { start })
    }

    @Test func routesChunksToMatchingEngineAndOffsetsToMeetingClock() async {
        let store = TranscriptStore()
        let mic = FakeTranscriptionEngine(label: "me")
        let system = FakeTranscriptionEngine(label: "them")
        let models = ModelSpy()
        let session = makeSession(store: store, models: models, mic: mic, system: system)

        let errors = await session.start()
        #expect(errors.isEmpty)
        #expect(models.prepared == [locale])
        #expect(await mic.startedLocale == locale)

        // Mic stream starts 1s after the meeting, system stream 3s after.
        await session.feed(chunk(atSeconds: 1), kind: .me)
        await session.feed(chunk(atSeconds: 3), kind: .them)
        await session.feed(chunk(atSeconds: 1.1), kind: .me)
        await session.finish()

        #expect(await mic.fedHostTimes.count == 2)
        #expect(await system.fedHostTimes.count == 1)
        #expect(await mic.finishCount == 1)

        let rows = store.segments.map { ($0.speaker, $0.text, ($0.start * 10).rounded() / 10) }
        #expect(rows.count == 3)
        #expect(rows[0] == (.me, "me 0", 1.0))
        #expect(rows[1] == (.me, "me 1", 2.0))
        #expect(rows[2] == (.them, "them 0", 3.0))
    }

    @Test func modelFailureStartsNoTranscribers() async {
        let store = TranscriptStore()
        let mic = FakeTranscriptionEngine()
        let models = ModelSpy()
        models.error = TranscriptionError.unavailable
        let session = makeSession(store: store, models: models, mic: mic, system: FakeTranscriptionEngine())

        let errors = await session.start()
        #expect(errors.count == 1)
        await session.feed(chunk(atSeconds: 0), kind: .me)
        await session.finish()
        #expect(await mic.fedHostTimes.isEmpty)
        #expect(store.segments.isEmpty)
    }

    @Test func oneEngineFailingLeavesTheOtherRunning() async {
        let store = TranscriptStore()
        let mic = FakeTranscriptionEngine(label: "me", failOnStart: true)
        let system = FakeTranscriptionEngine(label: "them")
        let session = makeSession(store: store, mic: mic, system: system)

        let errors = await session.start()
        #expect(errors.count == 1)
        await session.feed(chunk(atSeconds: 0), kind: .me)
        await session.feed(chunk(atSeconds: 0), kind: .them)
        await session.finish()
        #expect(store.segments.map(\.text) == ["them 0"])
    }

    @Test func captureControllerFeedsTranscription() async throws {
        let store = TranscriptStore()
        let mic = FakeTranscriptionEngine(label: "me")
        let system = FakeTranscriptionEngine(label: "them")
        let session = makeSession(store: store, mic: mic, system: system)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let controller = CaptureController(
            mic: FakeAudioSource(chunkCount: 3), system: FakeAudioSource(chunkCount: 2),
            debugSettings: DebugSettings(defaults: defaults), requestMicPermission: { true }, transcription: session)

        await controller.start()
        await controller.stop()

        #expect(await mic.fedHostTimes.count == 3)
        #expect(await system.fedHostTimes.count == 2)
        #expect(store.segments.filter { $0.speaker == .me }.count == 3)
        #expect(store.segments.filter { $0.speaker == .them }.count == 2)
    }
}
