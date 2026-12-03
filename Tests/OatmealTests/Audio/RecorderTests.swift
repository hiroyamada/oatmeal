import AVFAudio
import Foundation
import Testing

@testable import Oatmeal

struct RecorderTests {
    @Test func writesReadableM4AOfTheRightDuration() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 2, offsets: [.me: 0])

        let url = MeetingFiles.audioURL(for: .me, in: dir.url)
        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(!FileManager.default.fileExists(atPath: MeetingFiles.audioURL(for: .them, in: dir.url).path))
        let duration = try TestAudioFiles.duration(of: url)
        #expect(abs(duration - 2) < 0.15)
        let file = try AVAudioFile(forReading: url)
        #expect(file.processingFormat.channelCount == 1)
    }

    @Test func convertsStereo44kToMono() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 1, offsets: [.them: 0], sampleRate: 44_100, channels: 2)
        let url = MeetingFiles.audioURL(for: .them, in: dir.url)
        let file = try AVAudioFile(forReading: url)
        #expect(file.processingFormat.channelCount == 1)
        let duration = try TestAudioFiles.duration(of: url)
        #expect(abs(duration - 1) < 0.15)
    }

    @Test func startOffsetsComeFromTheMeetingClock() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let recorder = Recorder(folder: dir.url, clock: MeetingClock(startHostTime: TestAudioFiles.clockStart))
        func chunk(at seconds: Double) -> AudioChunk {
            AudioChunk(
                buffer: TestSignals.sine(), hostTime: TestAudioFiles.clockStart + AVAudioTime.hostTime(forSeconds: seconds))
        }
        await recorder.append(chunk(at: 1.25), kind: .me)
        await recorder.append(chunk(at: 1.35), kind: .me)
        await recorder.append(chunk(at: 3.5), kind: .them)
        let offsets = await recorder.finish()
        #expect(abs((offsets["me"] ?? -1) - 1.25) < 0.001)
        #expect(abs((offsets["them"] ?? -1) - 3.5) < 0.001)
        // Finishing again is harmless and later chunks are ignored.
        await recorder.append(chunk(at: 9), kind: .me)
        #expect(await recorder.finish() == offsets)
    }

    @Test func recordsNothingWhenNoChunksArrive() async {
        let dir = TempDirectory()
        defer { dir.remove() }
        let recorder = Recorder(folder: dir.url, clock: MeetingClock(startHostTime: 1))
        #expect(await recorder.finish().isEmpty)
        #expect(MeetingFiles.availableAudio(in: dir.url).isEmpty)
    }
}
