import AVFAudio
import os

/// Captures the microphone through `AVAudioEngine` with voice processing (echo cancellation) on.
actor MicCapture: AudioCaptureSource {
    private let logger = Logger(category: "Audio")
    private var engine: AVAudioEngine?
    private var continuation: AsyncStream<AudioChunk>.Continuation?

    func start() async throws -> AsyncStream<AudioChunk> {
        guard engine == nil else { throw AudioCaptureError.alreadyRunning }

        let engine = AVAudioEngine()
        let input = engine.inputNode
        // Voice processing must be enabled before the engine starts. It cancels the speaker
        // output from the mic signal so "them" isn't also transcribed as "me".
        try input.setVoiceProcessingEnabled(true)
        // Keep other apps' audio (the call itself) at full volume.
        input.voiceProcessingOtherAudioDuckingConfiguration = AVAudioVoiceProcessingOtherAudioDuckingConfiguration(
            enableAdvancedDucking: false, duckingLevel: .min)

        let (stream, continuation) = AsyncStream.makeStream(of: AudioChunk.self, bufferingPolicy: .bufferingNewest(64))
        // format nil: use the node's own format (it changes when voice processing is on).
        input.installTap(onBus: 0, bufferSize: 4096, format: nil, block: MicTapBlock.make(continuation: continuation))

        do {
            engine.prepare()
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            continuation.finish()
            throw error
        }
        self.engine = engine
        self.continuation = continuation
        logger.info("Mic capture started")
        return stream
    }

    func stop() async {
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        continuation?.finish()
        continuation = nil
        self.engine = nil
        logger.info("Mic capture stopped")
    }
}
