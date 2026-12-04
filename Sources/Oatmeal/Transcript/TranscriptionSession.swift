import Foundation
import os

/// Runs the me/them transcribers for one meeting and fans chunks out to the matching one.
@MainActor
final class TranscriptionSession {
    private let store: TranscriptStore
    private let models: (any SpeechModelPreparing)?
    private let resolveLocale: @MainActor () async -> Locale
    private let makeEngine: @Sendable () -> any TranscriptionEngine
    private let now: @MainActor () -> UInt64
    private let logger = Logger(category: "Transcription")
    private var transcribers: [AudioStreamKind: StreamTranscriber] = [:]
    private var finishedOffsets: [String: TimeInterval] = [:]
    /// The meeting clock; nil until `start()` has prepared the model. The recorder shares it.
    private(set) var clock: MeetingClock?

    /// Per-stream start offsets (keys "me"/"them"); only streams that have received audio appear.
    var streamOffsets: [String: TimeInterval] {
        var result = finishedOffsets
        for (kind, transcriber) in transcribers {
            if let offset = transcriber.offset { result[kind.rawValue] = offset }
        }
        return result
    }

    init(
        store: TranscriptStore,
        models: (any SpeechModelPreparing)?,
        resolveLocale: @escaping @MainActor () async -> Locale,
        makeEngine: @escaping @Sendable () -> any TranscriptionEngine,
        now: @escaping @MainActor () -> UInt64 = { mach_absolute_time() }
    ) {
        self.store = store
        self.models = models
        self.resolveLocale = resolveLocale
        self.makeEngine = makeEngine
        self.now = now
    }

    /// Prepares the model and starts both transcribers, then starts the meeting clock.
    /// Returns error messages; capture should continue regardless.
    func start() async -> [String] {
        store.reset()
        transcribers = [:]
        finishedOffsets = [:]
        var errors: [String] = []
        let locale = await resolveLocale()
        do {
            try await models?.prepare(locale: locale)
        } catch {
            return ["Transcription unavailable: \(error.localizedDescription)"]
        }

        // Created after the (possibly slow) model download so audio time 0 is when capture begins.
        let clock = MeetingClock(startHostTime: now())
        self.clock = clock
        for (kind, speaker) in [(AudioStreamKind.me, TranscriptSpeaker.me), (.them, .them)] {
            let transcriber = StreamTranscriber(speaker: speaker, engine: makeEngine(), clock: clock, store: store)
            do {
                try await transcriber.start(locale: locale)
                transcribers[kind] = transcriber
            } catch {
                logger.error("Transcriber \(kind.rawValue, privacy: .public) failed to start: \(error.localizedDescription)")
                errors.append("Transcription (\(kind.rawValue)) failed to start: \(error.localizedDescription)")
            }
        }
        return errors
    }

    func feed(_ chunk: AudioChunk, kind: AudioStreamKind) async {
        await transcribers[kind]?.feed(chunk)
    }

    /// Flushes both transcribers so the last results land in the store.
    func finish() async {
        for transcriber in transcribers.values { await transcriber.finish() }
        finishedOffsets = streamOffsets
        transcribers = [:]
    }
}
