import AVFAudio
import Foundation

/// The meeting's single clock: seconds since the meeting started, measured on the host clock
/// that every capture buffer is stamped with.
struct MeetingClock: Sendable {
    /// Host time (`mach_absolute_time` units) when the meeting started.
    let startHostTime: UInt64

    /// Seconds from the meeting start to `hostTime`; negative if the buffer predates the start.
    func seconds(forHostTime hostTime: UInt64) -> TimeInterval {
        if hostTime >= startHostTime {
            return AVAudioTime.seconds(forHostTime: hostTime - startHostTime)
        }
        return -AVAudioTime.seconds(forHostTime: startHostTime - hostTime)
    }
}
