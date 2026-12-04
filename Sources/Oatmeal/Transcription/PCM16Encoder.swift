import AVFAudio

/// Encodes mono Int16 buffers as raw little-endian bytes (Apple Silicon is little-endian) for a `linear16` stream.
enum PCM16Encoder {
    /// 16 kHz mono signed 16-bit, the format sent to Deepgram.
    static var deepgramFormat: AVAudioFormat? {
        AVAudioFormat(
            commonFormat: .pcmFormatInt16, sampleRate: Double(DeepgramQuery.sampleRate), channels: 1, interleaved: true)
    }

    static func data(from buffer: AVAudioPCMBuffer) -> Data? {
        guard buffer.format.commonFormat == .pcmFormatInt16, buffer.frameLength > 0,
            let samples = buffer.int16ChannelData?[0]
        else { return nil }
        return Data(bytes: samples, count: Int(buffer.frameLength) * MemoryLayout<Int16>.size)
    }
}
