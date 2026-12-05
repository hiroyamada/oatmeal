import Foundation
import os

/// A meeting read back from disk.
struct LoadedMeeting: Sendable {
    let summary: MeetingSummary
    let segments: [TranscriptSegment]
    let scratch: String
}

/// Creates, lists and loads meeting folders under one root (`~/Documents/<AppInfo.name>` by default).
struct MeetingRepository: Sendable {
    let root: URL
    /// Moves a folder to the Trash. Injectable so tests need not touch the real Trash.
    let trashItem: @Sendable (URL) throws -> Void
    private let logger = Logger(category: "Storage")

    init(
        root: URL = MeetingRepository.defaultRoot,
        trashItem: @escaping @Sendable (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) {
        self.root = root
        self.trashItem = trashItem
    }

    static var defaultRoot: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
        return documents.appendingPathComponent(AppInfo.name, isDirectory: true)
    }

    /// Creates the folder (never reusing an existing one) and writes the initial `meta.json`.
    func create(
        title: String = MeetingFolderName.defaultTitle, startedAt: Date, localeIdentifier: String?, engines: [String],
        attendees: [String]? = nil
    ) throws -> MeetingSummary {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        let baseName = MeetingFolderName.make(date: startedAt, title: title)
        var folder = root.appendingPathComponent(baseName, isDirectory: true)
        var suffix = 2
        while fileManager.fileExists(atPath: folder.path) {
            folder = root.appendingPathComponent("\(baseName) \(suffix)", isDirectory: true)
            suffix += 1
        }
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: false)
        let meta = MeetingMeta(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? MeetingFolderName.defaultTitle : title,
            startedAt: startedAt, endedAt: nil, localeIdentifier: localeIdentifier, engines: engines, streamOffsets: [:],
            attendees: attendees)
        try meta.write(to: folder)
        return MeetingSummary(folder: folder, meta: meta)
    }

    /// Past meetings, newest first. Folders without usable metadata are kept only if their name carries
    /// a date (so a damaged meta.json does not hide the meeting); anything else is ignored.
    func list() -> [MeetingSummary] {
        let keys: [URLResourceKey] = [.isDirectoryKey]
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        else { return [] }
        let summaries = entries.compactMap { url -> MeetingSummary? in
            guard (try? url.resourceValues(forKeys: Set(keys)).isDirectory) == true else { return nil }
            if let meta = try? MeetingMeta.read(from: url) { return MeetingSummary(folder: url, meta: meta) }
            guard let parsed = MeetingFolderName.parse(url.lastPathComponent) else { return nil }
            let meta = MeetingMeta(
                title: parsed.title, startedAt: parsed.date, endedAt: nil, localeIdentifier: nil, engines: [],
                streamOffsets: [:])
            return MeetingSummary(folder: url, meta: meta)
        }
        return summaries.sorted {
            ($0.meta.startedAt, $0.id) > ($1.meta.startedAt, $1.id)
        }
    }

    func load(_ summary: MeetingSummary) -> LoadedMeeting {
        let scratch = (try? String(contentsOf: MeetingFiles.scratchURL(in: summary.folder), encoding: .utf8)) ?? ""
        let segments = TranscriptLog.read(from: MeetingFiles.transcriptURL(in: summary.folder))
        return LoadedMeeting(summary: summary, segments: segments, scratch: scratch)
    }

    func writeScratch(_ text: String, to folder: URL) throws {
        try text.write(to: MeetingFiles.scratchURL(in: folder), atomically: true, encoding: .utf8)
    }

    /// Moves a meeting folder (audio included) to the Trash. Returns false, leaving the meeting in place,
    /// if that fails. Refuses anything that is not a direct child of the root.
    @discardableResult
    func moveToTrash(_ summary: MeetingSummary) -> Bool {
        guard summary.folder.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL else {
            logger.error("Refusing to trash a folder outside the meetings root")
            return false
        }
        do {
            try trashItem(summary.folder)
            return true
        } catch {
            logger.error("Could not move meeting to Trash: \(error.localizedDescription)")
            return false
        }
    }

    /// Removes a meeting folder and everything in it (audio included). Only for meetings the library has
    /// judged accidental: short, with no transcript and no scratch notes.
    func discard(_ summary: MeetingSummary) {
        do {
            try FileManager.default.removeItem(at: summary.folder)
        } catch {
            logger.error("Could not remove empty meeting: \(error.localizedDescription)")
        }
    }

    /// Removes a just-created meeting folder if nothing was recorded or typed in it.
    func discardIfEmpty(_ summary: MeetingSummary) {
        let folder = summary.folder
        let known: Set<String> = [MeetingFiles.meta, MeetingFiles.transcript, MeetingFiles.scratch]
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path),
            Set(names).isSubset(of: known)
        else { return }
        let hasContent = [MeetingFiles.transcript, MeetingFiles.scratch].contains { name in
            let size = (try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(name).path)[.size]
                as? NSNumber)?.intValue ?? 0
            return size > 0
        }
        guard !hasContent else { return }
        try? FileManager.default.removeItem(at: folder)
    }
}
