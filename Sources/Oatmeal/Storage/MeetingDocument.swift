import Foundation
import Observation
import os

/// One open meeting (live or past): editable title and scratch pad, autosaved; transcript for past meetings.
@MainActor
@Observable
final class MeetingDocument: Identifiable {
    nonisolated let folder: URL
    private(set) var meta: MeetingMeta
    /// Finalized transcript of a finished meeting. While live, the transcript is in the `TranscriptStore`.
    var segments: [TranscriptSegment]
    private(set) var isLive: Bool

    var scratch: String {
        didSet {
            guard scratch != oldValue else { return }
            scratchDirty = true
            saver.schedule()
        }
    }

    @ObservationIgnored private let repository: MeetingRepository
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private lazy var saver = DebouncedAction(delay: saveDelay, sleep: sleep) { [weak self] in
        self?.save()
    }
    @ObservationIgnored private var scratchDirty = false
    @ObservationIgnored private var metaDirty = false
    @ObservationIgnored private let logger = Logger(category: "Storage")

    nonisolated var id: String { folder.lastPathComponent }

    init(
        loaded: LoadedMeeting, repository: MeetingRepository, isLive: Bool = false,
        saveDelay: Duration = .seconds(1),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        folder = loaded.summary.folder
        meta = loaded.summary.meta
        segments = loaded.segments
        scratch = loaded.scratch
        self.isLive = isLive
        self.repository = repository
        self.saveDelay = saveDelay
        self.sleep = sleep
    }

    var summary: MeetingSummary { MeetingSummary(folder: folder, meta: meta) }

    var title: String {
        get { meta.title }
        set { updateMeta { $0.title = newValue } }
    }

    func updateMeta(_ change: (inout MeetingMeta) -> Void) {
        var updated = meta
        change(&updated)
        guard updated != meta else { return }
        meta = updated
        metaDirty = true
        saver.schedule()
    }

    /// Marks the meeting finished: stores the final transcript and writes everything out.
    func finish(segments finalSegments: [TranscriptSegment], endedAt: Date, streamOffsets: [String: TimeInterval]) {
        segments = finalSegments
        isLive = false
        updateMeta {
            $0.endedAt = endedAt
            $0.streamOffsets = streamOffsets
        }
        flush()
    }

    /// Replaces the saved transcript (e.g. after re-transcription): rewrites transcript.jsonl atomically,
    /// then updates what is shown and the metadata.
    func replaceTranscript(_ newSegments: [TranscriptSegment], engineName: String, localeIdentifier: String?) throws {
        try TranscriptLog.rewrite(newSegments, to: MeetingFiles.transcriptURL(in: folder))
        segments = newSegments
        updateMeta {
            if !$0.engines.contains(engineName) { $0.engines.append(engineName) }
            if let localeIdentifier { $0.localeIdentifier = localeIdentifier }
        }
    }

    /// Writes any unsaved changes now.
    func flush() {
        saver.flush()
        save()
    }

    private func save() {
        if scratchDirty {
            scratchDirty = false
            do { try repository.writeScratch(scratch, to: folder) } catch {
                scratchDirty = true
                logger.error("Could not save scratch pad: \(error.localizedDescription)")
            }
        }
        if metaDirty {
            metaDirty = false
            do { try meta.write(to: folder) } catch {
                metaDirty = true
                logger.error("Could not save meeting metadata: \(error.localizedDescription)")
            }
        }
    }
}
