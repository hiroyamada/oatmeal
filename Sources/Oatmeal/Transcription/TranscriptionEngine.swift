import Foundation

/// A speech-to-text engine for one audio stream. Engines are actors so they can be fed from any task.
protocol TranscriptionEngine: Sendable {
    /// Prepares the engine (downloading assets if needed) and returns the stream of results.
    /// The stream finishes after `finish()`.
    func start(locale: Locale) async throws -> AsyncStream<TranscriptEvent>
    /// Feeds the next chunk of audio, in capture order. Chunks may be in any PCM format.
    func feed(_ chunk: AudioChunk) async
    /// Flushes pending audio, emits the last final results and finishes the event stream.
    func finish() async
}
