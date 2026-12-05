import Foundation
import Observation
import os

/// The list of meetings in the sidebar, the selection, and the document being shown.
@MainActor
@Observable
final class MeetingLibrary {
    private(set) var summaries: [MeetingSummary] = []
    private(set) var document: MeetingDocument?
    /// The meeting being recorded right now, if any.
    private(set) var live: MeetingDocument?

    var selection: String? {
        didSet { if selection != oldValue { open(selection) } }
    }

    @ObservationIgnored let repository: MeetingRepository
    @ObservationIgnored private let logger = Logger(category: "Storage")

    init(repository: MeetingRepository = MeetingRepository()) {
        self.repository = repository
    }

    func reload() {
        var all = repository.list()
        if let live, !all.contains(where: { $0.id == live.id }) { all.insert(live.summary, at: 0) }
        summaries = all
    }

    /// Title as currently edited, for rows whose meeting is open.
    func title(for summary: MeetingSummary) -> String {
        if let document, document.id == summary.id { return document.title }
        if let live, live.id == summary.id { return live.title }
        return summary.meta.title
    }

    func isLive(_ summary: MeetingSummary) -> Bool { live?.id == summary.id }

    /// Creates the folder for a new meeting and shows it. A known title (e.g. from the calendar) is used
    /// for the folder name as well as the metadata.
    func beginLive(
        title: String = MeetingFolderName.defaultTitle, startedAt: Date, localeIdentifier: String?, engines: [String],
        attendees: [String]? = nil
    ) throws -> MeetingDocument {
        let summary = try repository.create(
            title: title, startedAt: startedAt, localeIdentifier: localeIdentifier, engines: engines,
            attendees: attendees)
        let doc = MeetingDocument(
            loaded: LoadedMeeting(summary: summary, segments: [], scratch: ""), repository: repository, isLive: true)
        document?.flush()
        live = doc
        summaries.insert(summary, at: 0)
        document = doc
        selection = doc.id
        return doc
    }

    /// Meetings shorter than this with no transcript and no scratch notes are treated as accidental
    /// Start/Stop presses and removed, audio included.
    static let accidentalMeetingLength: TimeInterval = 60

    /// Ends the live meeting. A meeting that never captured anything, or a short one with nothing
    /// transcribed or typed, is removed.
    /// Returns the meeting if it was kept.
    @discardableResult
    func finishLive(
        segments: [TranscriptSegment], endedAt: Date, streamOffsets: [String: TimeInterval], captureStarted: Bool
    ) -> MeetingDocument? {
        guard let doc = live else { return nil }
        doc.finish(segments: segments, endedAt: endedAt, streamOffsets: streamOffsets)
        live = nil
        let isEmpty = segments.isEmpty && doc.scratch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let isShort = endedAt.timeIntervalSince(doc.meta.startedAt) < Self.accidentalMeetingLength
        if isEmpty && (!captureStarted || isShort) {
            if captureStarted {
                repository.discard(doc.summary)
            } else {
                repository.discardIfEmpty(doc.summary)
            }
            summaries.removeAll { $0.id == doc.id }
            if selection == doc.id {
                document = nil
                selection = nil
            }
            return nil
        }
        reload()
        return doc
    }

    /// Whether the meeting can be moved to the Trash: it exists and is not being recorded.
    func canMoveToTrash(id: String) -> Bool {
        live?.id != id && summaries.contains { $0.id == id }
    }

    /// Moves a past meeting's folder to the Trash and updates the list. Selection moves to the neighbouring
    /// meeting (the next older one, else the previous) when the trashed meeting was selected.
    /// The live meeting cannot be trashed. On failure the meeting stays where it is.
    @discardableResult
    func moveToTrash(id: String) -> Bool {
        guard canMoveToTrash(id: id), let index = summaries.firstIndex(where: { $0.id == id }) else { return false }
        let summary = summaries[index]
        if document?.id == id { document?.flush() }
        guard repository.moveToTrash(summary) else { return false }
        summaries.remove(at: index)
        if selection == id {
            let neighbour = summaries.indices.contains(index) ? summaries[index].id : summaries.last?.id
            document = nil
            selection = neighbour
        }
        return true
    }

    /// The current title of a meeting, including unsaved edits; nil if it is not in the list.
    func currentTitle(id: String) -> String? {
        if let document, document.id == id { return document.title }
        if let live, live.id == id { return live.title }
        return summaries.first { $0.id == id }?.meta.title
    }

    /// Sets a meeting's title the way a user edit does: through the open document if there is one (saved to
    /// meta.json, folder name kept), otherwise straight to meta.json. The sidebar list is updated either way.
    func setTitle(_ title: String, id: String) {
        if let document, document.id == id {
            document.title = title
            document.flush()
        } else if let live, live.id == id {
            live.title = title
            live.flush()
        } else if let summary = summaries.first(where: { $0.id == id }) {
            var meta = summary.meta
            meta.title = title
            do { try meta.write(to: summary.folder) } catch {
                logger.error("Could not save meeting title: \(error.localizedDescription)")
                return
            }
        }
        if let index = summaries.firstIndex(where: { $0.id == id }) { summaries[index].meta.title = title }
    }

    /// Saves everything open. Used on window close and app termination.
    func flushAll() {
        document?.flush()
        live?.flush()
    }

    private func open(_ id: String?) {
        document?.flush()
        reload()
        guard let id else {
            document = nil
            return
        }
        if let live, live.id == id {
            document = live
            return
        }
        guard let summary = summaries.first(where: { $0.id == id }) else {
            document = nil
            return
        }
        document = MeetingDocument(loaded: repository.load(summary), repository: repository)
    }
}
