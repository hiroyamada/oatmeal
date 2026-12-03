import Foundation
import os

/// Records each stream of one meeting to `me.m4a` / `them.m4a` in the meeting folder.
/// Every chunk the transcribers get is also given to `append`.
actor Recorder {
    private let folder: URL
    private let clock: MeetingClock
    private let logger = Logger(category: "Audio")
    private var streams: [AudioStreamKind: RecordingStream] = [:]
    private var failedKinds: Set<AudioStreamKind> = []
    private var isFinished = false

    init(folder: URL, clock: MeetingClock) {
        self.folder = folder
        self.clock = clock
    }

    /// Start offsets (seconds since the meeting start of each stream's first chunk), keyed "me"/"them".
    /// These are computed exactly like the transcribers' offsets, from the same `MeetingClock`.
    var startOffsets: [String: TimeInterval] {
        Dictionary(uniqueKeysWithValues: streams.map { ($0.key.rawValue, $0.value.startOffset) })
    }

    func append(_ chunk: AudioChunk, kind: AudioStreamKind) async {
        guard !isFinished, !failedKinds.contains(kind) else { return }
        if streams[kind] == nil {
            do {
                streams[kind] = try RecordingStream(
                    url: MeetingFiles.audioURL(for: kind, in: folder),
                    startOffset: clock.seconds(forHostTime: chunk.hostTime))
            } catch {
                failedKinds.insert(kind)
                logger.error("Cannot record \(kind.rawValue, privacy: .public): \(error.localizedDescription)")
                return
            }
        }
        await streams[kind]?.append(chunk)
    }

    /// Finalizes the files and returns the start offsets. Safe to call more than once.
    @discardableResult
    func finish() async -> [String: TimeInterval] {
        if !isFinished {
            isFinished = true
            for stream in streams.values {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    stream.finish { continuation.resume() }
                }
            }
        }
        return startOffsets
    }
}
