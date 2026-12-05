import AVFoundation
import Foundation

/// An `AVMutableComposition` of a meeting's audio files, aligned on the meeting clock.
struct MeetingComposition {
    /// Meeting-clock time (seconds since meeting start) that composition time zero corresponds to:
    /// the earliest stream start offset.
    let base: TimeInterval
    let composition: AVMutableComposition
    let tracks: [AudioStreamKind: AVMutableCompositionTrack]
    /// Composition time at which each stream's audio begins (its offset minus `base`).
    let insertTimes: [AudioStreamKind: TimeInterval]

    var duration: TimeInterval { composition.duration.seconds }

    /// Builds the composition from whichever of me.m4a / them.m4a exist in `folder`.
    /// Offsets come from `meta.json`'s `streamOffsets`; a missing offset counts as 0.
    static func build(folder: URL, offsets: [String: TimeInterval]) async throws -> MeetingComposition {
        var sources: [(kind: AudioStreamKind, url: URL, offset: TimeInterval)] = []
        for kind in MeetingFiles.availableAudio(in: folder) {
            sources.append((kind, MeetingFiles.audioURL(for: kind, in: folder), offsets[kind.rawValue] ?? 0))
        }
        let base = sources.map(\.offset).min() ?? 0
        let composition = AVMutableComposition()
        var tracks: [AudioStreamKind: AVMutableCompositionTrack] = [:]
        var insertTimes: [AudioStreamKind: TimeInterval] = [:]
        for source in sources {
            let asset = AVURLAsset(url: source.url)
            let duration = try await asset.load(.duration)
            guard let assetTrack = try await asset.loadTracks(withMediaType: .audio).first,
                let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            else { continue }
            let insertTime = source.offset - base
            try track.insertTimeRange(
                CMTimeRange(start: .zero, duration: duration), of: assetTrack,
                at: CMTime(seconds: insertTime, preferredTimescale: 48_000))
            tracks[source.kind] = track
            insertTimes[source.kind] = insertTime
        }
        return MeetingComposition(base: base, composition: composition, tracks: tracks, insertTimes: insertTimes)
    }
}
