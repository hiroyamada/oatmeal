import Foundation

/// Pure logic for "the call ended": a recording that saw a call app using the microphone is call-linked,
/// and once no call app has used the microphone for the grace period, the call is over. Feed it one
/// reading per poll.
struct CallEndDetector {
    static let defaultGrace: TimeInterval = 15

    private let grace: TimeInterval
    private var isCallLinked = false
    private var lastCallActivity: Date?
    private var hasSignaled = false

    init(grace: TimeInterval = CallEndDetector.defaultGrace) {
        self.grace = grace
    }

    /// Returns true exactly once per recording, when the call has ended. A recording that never saw a
    /// call app never returns true. State resets as soon as `isRecording` is false.
    mutating func update(callAppsUsingMic: Set<CallApp>, isRecording: Bool, now: Date) -> Bool {
        guard isRecording else {
            self = CallEndDetector(grace: grace)
            return false
        }
        if !callAppsUsingMic.isEmpty {
            isCallLinked = true
            lastCallActivity = now
            return false
        }
        guard isCallLinked, !hasSignaled, let last = lastCallActivity, now.timeIntervalSince(last) >= grace else {
            return false
        }
        hasSignaled = true
        return true
    }
}
