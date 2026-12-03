@testable import Oatmeal

struct FakeAudioSourceError: Error {}

/// Yields synthetic chunks as soon as it is started and finishes its stream on `stop()`.
actor FakeAudioSource: AudioCaptureSource {
    private let chunkCount: Int
    private let amplitude: Float
    private let failOnStart: Bool
    private var continuation: AsyncStream<AudioChunk>.Continuation?
    private(set) var startCount = 0
    private(set) var stopCount = 0

    init(chunkCount: Int = 5, amplitude: Float = 1, failOnStart: Bool = false) {
        self.chunkCount = chunkCount
        self.amplitude = amplitude
        self.failOnStart = failOnStart
    }

    func start() async throws -> AsyncStream<AudioChunk> {
        startCount += 1
        if failOnStart { throw FakeAudioSourceError() }
        let (stream, continuation) = AsyncStream.makeStream(of: AudioChunk.self)
        for index in 0..<chunkCount {
            let buffer = TestSignals.sine(amplitude: amplitude)
            continuation.yield(AudioChunk(buffer: buffer, hostTime: UInt64(index)))
        }
        self.continuation = continuation
        return stream
    }

    func stop() async {
        stopCount += 1
        continuation?.finish()
        continuation = nil
    }
}
