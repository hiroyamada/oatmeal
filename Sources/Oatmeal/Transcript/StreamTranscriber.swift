import Foundation
import os

/// Transcribes one stream: feeds its chunks to an engine and puts the results, shifted onto the
/// meeting clock, into the store.
@MainActor
final class StreamTranscriber {
    let speaker: TranscriptSpeaker
    private let engine: any TranscriptionEngine
    private let clock: MeetingClock
    private let store: TranscriptStore
    /// Seconds since the meeting start of this stream's first chunk; nil until a chunk arrives.
    private(set) var offset: TimeInterval?
    private var eventsTask: Task<Void, Never>?

    init(speaker: TranscriptSpeaker, engine: any TranscriptionEngine, clock: MeetingClock, store: TranscriptStore) {
        self.speaker = speaker
        self.engine = engine
        self.clock = clock
        self.store = store
    }

    func start(locale: Locale) async throws {
        let events = try await engine.start(locale: locale)
        eventsTask = Task { [weak self] in
            for await event in events {
                self?.handle(event)
            }
        }
    }

    func feed(_ chunk: AudioChunk) async {
        guard eventsTask != nil else { return }
        if offset == nil {
            // Engine time 0 is this stream's first chunk.
            offset = clock.seconds(forHostTime: chunk.hostTime)
        }
        await engine.feed(chunk)
    }

    func finish() async {
        guard eventsTask != nil else { return }
        await engine.finish()
        await eventsTask?.value
        eventsTask = nil
    }

    private func handle(_ event: TranscriptEvent) {
        store.apply(event.shifted(by: offset ?? 0), speaker: speaker)
    }
}
