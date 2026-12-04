import AVFAudio
import Testing

@testable import Oatmeal

struct MeetingClockTests {
    @Test func convertsHostTimeToSecondsSinceStart() {
        let start: UInt64 = 1_000_000_000
        let clock = MeetingClock(startHostTime: start)
        let later = start + AVAudioTime.hostTime(forSeconds: 2.5)
        #expect(abs(clock.seconds(forHostTime: later) - 2.5) < 0.001)
        #expect(clock.seconds(forHostTime: start) == 0)
    }

    @Test func timesBeforeStartAreNegative() {
        let start: UInt64 = 1_000_000_000
        let clock = MeetingClock(startHostTime: start)
        let earlier = start - AVAudioTime.hostTime(forSeconds: 1)
        #expect(abs(clock.seconds(forHostTime: earlier) + 1) < 0.001)
    }

    @Test func eventShiftMovesBothEnds() {
        let event = TranscriptEvent(text: "x", isFinal: true, start: 1, end: 2).shifted(by: 10)
        #expect(event.start == 11)
        #expect(event.end == 12)
    }
}
