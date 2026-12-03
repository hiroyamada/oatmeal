import AVFAudio

/// Synthetic audio for tests.
enum TestSignals {
    /// Non-interleaved float32 sine buffer. Amplitude 0 gives silence.
    static func sine(
        frames: Int = 4800, sampleRate: Double = 48_000, channels: AVAudioChannelCount = 1,
        amplitude: Float = 1, frequency: Double = 440
    ) -> AVAudioPCMBuffer {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: channels, interleaved: false),
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
            let data = buffer.floatChannelData
        else { fatalError("Cannot create test buffer") }
        buffer.frameLength = AVAudioFrameCount(frames)
        for channel in 0..<Int(channels) {
            for frame in 0..<frames {
                data[channel][frame] = amplitude * Float(sin(2 * Double.pi * frequency * Double(frame) / sampleRate))
            }
        }
        return buffer
    }
}
