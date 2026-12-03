/// A source of captured audio (microphone, system audio, or a fake in tests).
protocol AudioCaptureSource: Sendable {
    /// Starts capturing and returns the stream of buffers. The stream finishes after `stop()`.
    func start() async throws -> AsyncStream<AudioChunk>
    /// Stops capturing and finishes the stream. Safe to call when not running.
    func stop() async
}
