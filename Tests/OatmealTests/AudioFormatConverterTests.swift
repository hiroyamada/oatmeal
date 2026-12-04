import AVFAudio
import Testing

@testable import Oatmeal

struct AudioFormatConverterTests {
    @Test func resamplesStereo48kTo16kMono() throws {
        let target = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: false))
        let converter = AudioFormatConverter(outputFormat: target)
        var total = 0
        for _ in 0..<10 {
            let buffer = TestSignals.sine(frames: 4800, sampleRate: 48_000, channels: 2, amplitude: 0.5)
            if let out = try converter.convert(AudioChunk(buffer: buffer, hostTime: 0)) {
                #expect(out.format == target)
                total += Int(out.frameLength)
            }
        }
        // 10 x 0.1 s at 16 kHz, allowing for resampler latency.
        #expect(total > 15_000 && total <= 16_100)
    }

    @Test func passesThroughMatchingFormat() throws {
        let buffer = TestSignals.sine(frames: 160, sampleRate: 16_000)
        let converter = AudioFormatConverter(outputFormat: buffer.format)
        let out = try converter.convert(AudioChunk(buffer: buffer, hostTime: 0))
        #expect(out === buffer)
    }
}
