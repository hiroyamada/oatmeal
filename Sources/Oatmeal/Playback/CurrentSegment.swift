import Foundation

enum CurrentSegment {
    /// The segment to highlight at `time` (meeting clock): the one with the latest `start <= time`.
    /// That is the segment containing `time` when there is one, otherwise the nearest preceding one
    /// (during a pause). Nil before the first segment starts.
    ///
    /// `tolerance` absorbs player time rounding: after seeking to a segment's start the player can
    /// report a time a few milliseconds earlier, which would otherwise highlight the previous line.
    static func id(in segments: [TranscriptSegment], at time: TimeInterval, tolerance: TimeInterval = 0.05) -> UUID? {
        var best: TranscriptSegment?
        for segment in segments where segment.start <= time + tolerance {
            if best == nil || segment.start >= (best?.start ?? 0) { best = segment }
        }
        return best?.id
    }
}
