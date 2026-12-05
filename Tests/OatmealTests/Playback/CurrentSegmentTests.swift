import Foundation
import Testing

@testable import Oatmeal

struct CurrentSegmentTests {
    private func segment(_ start: Double, _ end: Double, _ speaker: TranscriptSpeaker = .me) -> TranscriptSegment {
        TranscriptSegment(id: UUID(), speaker: speaker, text: "t", start: start, end: end, isFinal: true)
    }

    @Test func picksContainingThenNearestPreceding() {
        let a = segment(1, 3)
        let b = segment(5, 7)
        let all = [a, b]
        #expect(CurrentSegment.id(in: all, at: 0.5) == nil)
        #expect(CurrentSegment.id(in: all, at: 1) == a.id)
        #expect(CurrentSegment.id(in: all, at: 2.9) == a.id)
        #expect(CurrentSegment.id(in: all, at: 4) == a.id)  // gap: nearest preceding
        #expect(CurrentSegment.id(in: all, at: 5) == b.id)
        #expect(CurrentSegment.id(in: all, at: 99) == b.id)
    }

    @Test func overlappingSpeakersPickTheLatestStart() {
        let a = segment(1, 10, .me)
        let b = segment(4, 6, .them)
        #expect(CurrentSegment.id(in: [a, b], at: 5) == b.id)
        #expect(CurrentSegment.id(in: [a, b], at: 8) == b.id)
    }

    /// The player can report a time a few milliseconds before the start it was asked to seek to.
    @Test func seekRoundingStillPicksTheSeekedSegment() {
        let a = segment(11.6, 14.2)
        let b = segment(14.2389, 18.6)
        #expect(CurrentSegment.id(in: [a, b], at: 14.2383) == b.id)
        #expect(CurrentSegment.id(in: [a, b], at: 11.59) == a.id)
    }

    @Test func emptyList() {
        #expect(CurrentSegment.id(in: [], at: 1) == nil)
    }

    @Test func muteAndSoloVolumes() {
        var mix = PlaybackMix()
        #expect(mix.volume(for: .me) == 1 && mix.volume(for: .them) == 1)
        mix.muted = [.me]
        #expect(mix.volume(for: .me) == 0 && mix.volume(for: .them) == 1)
        mix.solo = .me  // solo wins over mute
        #expect(mix.volume(for: .me) == 1 && mix.volume(for: .them) == 0)
    }
}
