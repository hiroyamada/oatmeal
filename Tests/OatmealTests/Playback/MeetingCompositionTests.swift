import AVFoundation
import Foundation
import Testing

@testable import Oatmeal

struct MeetingCompositionTests {
    @Test func insertTimesMatchMetaOffsetsRelativeToTheEarlierStream() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 2, offsets: [.me: 1.0, .them: 3.5])
        let offsets = ["me": 1.0, "them": 3.5]

        let built = try await MeetingComposition.build(folder: dir.url, offsets: offsets)
        #expect(built.base == 1.0)
        #expect(abs((built.insertTimes[.me] ?? -1) - 0) < 0.001)
        #expect(abs((built.insertTimes[.them] ?? -1) - 2.5) < 0.001)
        for kind in [AudioStreamKind.me, .them] {
            let segment = try #require(built.tracks[kind]?.segments.first { !$0.isEmpty })
            #expect(abs(segment.timeMapping.target.start.seconds - (built.insertTimes[kind] ?? -1)) < 0.001)
        }
        // Total length: them ends at 2.5 + 2 = 4.5 composition seconds.
        #expect(abs(built.duration - 4.5) < 0.15)
    }

    @Test func handlesASingleStream() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 1, offsets: [.them: 2.0])

        let built = try await MeetingComposition.build(folder: dir.url, offsets: ["them": 2.0])
        #expect(built.tracks.count == 1)
        #expect(built.base == 2.0)
        #expect(abs((built.insertTimes[.them] ?? -1) - 0) < 0.001)
        #expect(abs(built.duration - 1) < 0.15)
    }

    @Test func emptyFolderGivesEmptyComposition() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let built = try await MeetingComposition.build(folder: dir.url, offsets: [:])
        #expect(built.tracks.isEmpty)
    }

    @MainActor
    @Test func playerExposesMeetingClockRange() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 2, offsets: [.me: 1.0, .them: 3.0])
        let player = MeetingPlayer(folder: dir.url, offsets: ["me": 1.0, "them": 3.0])
        await player.load()
        #expect(player.isReady)
        #expect(player.startTime == 1.0)
        #expect(abs(player.endTime - 5.0) < 0.15)
        #expect(player.availableStreams == [.me, .them])
        player.seek(to: 0)  // clamps to the start of the audio
        #expect(player.currentTime == 1.0)
        player.toggleSolo(.them)
        #expect(player.mix.volume(for: .me) == 0)
    }
}
