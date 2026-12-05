import AVFAudio
import Foundation

@testable import Oatmeal

/// Writes real m4a files through the `Recorder` from synthetic chunks.
enum TestAudioFiles {
    static let clockStart: UInt64 = 5_000_000_000

    /// Records `seconds` of 48 kHz mono sine per stream, each starting at its given offset on the meeting clock.
    static func record(
        into folder: URL, seconds: Double, offsets: [AudioStreamKind: Double], sampleRate: Double = 48_000,
        channels: AVAudioChannelCount = 1
    ) async {
        let recorder = Recorder(folder: folder, clock: MeetingClock(startHostTime: clockStart))
        let framesPerChunk = Int(sampleRate / 10)
        let chunkCount = Int(seconds * 10)
        for (kind, offset) in offsets {
            for index in 0..<chunkCount {
                let time = offset + Double(index) / 10
                let chunk = AudioChunk(
                    buffer: TestSignals.sine(frames: framesPerChunk, sampleRate: sampleRate, channels: channels, amplitude: 0.5),
                    hostTime: clockStart + AVAudioTime.hostTime(forSeconds: time))
                await recorder.append(chunk, kind: kind)
            }
        }
        await recorder.finish()
    }

    static func duration(of url: URL) throws -> Double {
        let file = try AVAudioFile(forReading: url)
        return Double(file.length) / file.processingFormat.sampleRate
    }
}
