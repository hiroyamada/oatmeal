/// Which side(s) are audible: per-stream mute and a single solo.
struct PlaybackMix: Equatable, Sendable {
    var muted: Set<AudioStreamKind> = []
    var solo: AudioStreamKind?

    /// 1 when the stream should be heard, else 0.
    func volume(for kind: AudioStreamKind) -> Float {
        if let solo { return kind == solo ? 1 : 0 }
        return muted.contains(kind) ? 0 : 1
    }
}
