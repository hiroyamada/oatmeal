import AVFAudio

/// Converts captured buffers to a fixed output format, keeping resampler state between calls.
/// Not thread-safe: own it from a single actor.
final class AudioFormatConverter {
    let outputFormat: AVAudioFormat
    private var converter: AVAudioConverter?
    private var converterInput: AVAudioFormat?

    init(outputFormat: AVAudioFormat) {
        self.outputFormat = outputFormat
    }

    /// Returns nil when the chunk produced no output yet (the resampler may buffer a little).
    func convert(_ chunk: AudioChunk) throws -> AVAudioPCMBuffer? {
        let input = chunk.buffer
        if input.format == outputFormat { return input }

        if converter == nil || converterInput != input.format {
            converter = AVAudioConverter(from: input.format, to: outputFormat)
            converterInput = input.format
            // Voice-processed mic input has several channels; only channel 0 is the echo-cancelled
            // voice (the rest are reference signals), so map it explicitly instead of mixing.
            if outputFormat.channelCount == 1, input.format.channelCount > 1 {
                converter?.channelMap = [0]
            }
        }
        guard let converter else {
            throw TranscriptionError.conversionFailed("no converter for \(input.format) to \(outputFormat)")
        }

        let ratio = outputFormat.sampleRate / input.format.sampleRate
        let capacity = AVAudioFrameCount((Double(input.frameLength) * ratio).rounded(.up)) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else {
            throw TranscriptionError.conversionFailed("cannot allocate output buffer")
        }

        var consumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return input
        }
        if status == .error {
            throw TranscriptionError.conversionFailed(error?.localizedDescription ?? "unknown error")
        }
        return output.frameLength > 0 ? output : nil
    }
}
