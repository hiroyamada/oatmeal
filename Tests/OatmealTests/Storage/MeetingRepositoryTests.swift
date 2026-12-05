import Foundation
import Testing

@testable import Oatmeal

struct MeetingRepositoryTests {
    private func date(_ offset: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + offset) }

    @Test func createWritesFolderAndMeta() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url.appendingPathComponent("root"))
        let summary = try repo.create(title: "Sync/1", startedAt: date(0), localeIdentifier: "ja_JP", engines: ["AppleSpeech"])
        #expect(summary.meta.title == "Sync/1")  // title keeps the user's text; folder name is sanitized
        #expect(summary.id.hasSuffix(" Sync 1"))
        #expect(try MeetingMeta.read(from: summary.folder) == summary.meta)
        #expect(!FileManager.default.fileExists(atPath: summary.folder.appendingPathComponent("notes.md").path))
    }

    @Test func sameMinuteMeetingsGetDistinctFolders() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let a = try repo.create(startedAt: date(0), localeIdentifier: nil, engines: [])
        let b = try repo.create(startedAt: date(0), localeIdentifier: nil, engines: [])
        #expect(a.folder != b.folder)
        #expect(repo.list().count == 2)
    }

    @Test func listsNewestFirstAndSkipsGarbage() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let old = try repo.create(title: "Old", startedAt: date(-86400), localeIdentifier: nil, engines: [])
        let new = try repo.create(title: "New", startedAt: date(0), localeIdentifier: nil, engines: [])
        let fm = FileManager.default
        try fm.createDirectory(at: dir.url.appendingPathComponent("random folder"), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: dir.url.appendingPathComponent("stray.txt"))
        // Corrupt meta in a folder with a dated name: still listed, from the folder name.
        let damaged = dir.url.appendingPathComponent("2020-01-02 0304 Damaged")
        try fm.createDirectory(at: damaged, withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: MeetingFiles.metaURL(in: damaged))
        // Corrupt meta in a folder with an undated name: skipped.
        let junk = dir.url.appendingPathComponent("junk")
        try fm.createDirectory(at: junk, withIntermediateDirectories: true)
        try Data("{broken".utf8).write(to: MeetingFiles.metaURL(in: junk))

        let listed = repo.list()
        #expect(listed.map(\.meta.title) == ["New", "Old", "Damaged"])
        #expect(listed.first?.id == new.id)
        #expect(listed[1].id == old.id)
    }

    @Test func listingMissingRootIsEmpty() {
        let repo = MeetingRepository(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)"))
        #expect(repo.list().isEmpty)
    }

    @Test func loadReadsMetaTranscriptAndScratch() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let summary = try repo.create(startedAt: date(0), localeIdentifier: nil, engines: [])
        try repo.writeScratch("- todo", to: summary.folder)
        let log = try TranscriptLog(url: MeetingFiles.transcriptURL(in: summary.folder))
        let segment = TranscriptSegment(id: UUID(), speaker: .them, text: "hi", start: 1, end: 2, isFinal: true)
        try await log.append(segment)
        await log.close()

        let loaded = repo.load(summary)
        #expect(loaded.scratch == "- todo")
        #expect(loaded.segments == [segment])
        #expect(loaded.summary == summary)
    }

    @Test func loadOfBareFolderGivesEmptyContent() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let summary = try repo.create(startedAt: date(0), localeIdentifier: nil, engines: [])
        let loaded = repo.load(summary)
        #expect(loaded.scratch.isEmpty)
        #expect(loaded.segments.isEmpty)
    }

    @Test func discardRemovesOnlyEmptyMeetings() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let empty = try repo.create(title: "Empty", startedAt: date(0), localeIdentifier: nil, engines: [])
        let used = try repo.create(title: "Used", startedAt: date(60), localeIdentifier: nil, engines: [])
        try repo.writeScratch("notes", to: used.folder)
        repo.discardIfEmpty(empty)
        repo.discardIfEmpty(used)
        #expect(repo.list().map(\.meta.title) == ["Used"])
    }
}

struct MeetingRepositoryCalendarTests {
    @Test func calendarTitleNamesFolderAndStoresAttendees() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repository = MeetingRepository(root: dir.url)
        let summary = try repository.create(
            title: "Design review", startedAt: Date(timeIntervalSince1970: 1_800_000_000), localeIdentifier: nil,
            engines: [], attendees: ["Ana"])
        #expect(summary.folder.lastPathComponent.hasSuffix("Design review"))
        #expect(summary.meta.title == "Design review")
        #expect(try MeetingMeta.read(from: summary.folder).attendees == ["Ana"])
    }
}

/// Trash behavior uses an injected trash function that moves folders into a temp "trash" directory,
/// so nothing touches the real Trash or ~/Documents.
@MainActor
struct MeetingTrashTests {
    private func date(_ offset: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + offset) }

    private func rig(failing: Bool = false) throws -> (dir: TempDirectory, library: MeetingLibrary, trash: URL) {
        let dir = TempDirectory()
        let trash = dir.url.appendingPathComponent("trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let repo = MeetingRepository(root: dir.url.appendingPathComponent("root")) { url in
            if failing { throw CocoaError(.fileWriteNoPermission) }
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
        return (dir, MeetingLibrary(repository: repo), trash)
    }

    @Test func movesFolderAndUpdatesList() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let repo = r.library.repository
        let a = try repo.create(title: "A", startedAt: date(0), localeIdentifier: nil, engines: [])
        try repo.writeScratch("keep me", to: a.folder)
        try Data("old".utf8).write(to: a.folder.appendingPathComponent("notes.md"))
        let b = try repo.create(title: "B", startedAt: date(-86400), localeIdentifier: nil, engines: [])
        r.library.reload()
        #expect(r.library.moveToTrash(id: a.id))
        #expect(!FileManager.default.fileExists(atPath: a.folder.path))
        #expect(FileManager.default.fileExists(atPath: r.trash.appendingPathComponent(a.id).appendingPathComponent("notes.md").path))
        #expect(r.library.summaries.map(\.id) == [b.id])
    }

    @Test func selectionMovesToNeighbour() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let repo = r.library.repository
        let newest = try repo.create(title: "New", startedAt: date(0), localeIdentifier: nil, engines: [])
        let middle = try repo.create(title: "Mid", startedAt: date(-100), localeIdentifier: nil, engines: [])
        let oldest = try repo.create(title: "Old", startedAt: date(-200), localeIdentifier: nil, engines: [])
        r.library.reload()
        r.library.selection = middle.id
        #expect(r.library.moveToTrash(id: middle.id))
        #expect(r.library.selection == oldest.id)
        #expect(r.library.document?.id == oldest.id)
        #expect(r.library.moveToTrash(id: oldest.id))
        #expect(r.library.selection == newest.id)  // last row falls back to the previous one
        #expect(r.library.moveToTrash(id: newest.id))
        #expect(r.library.selection == nil)
        #expect(r.library.document == nil)
    }

    @Test func trashingAnotherMeetingKeepsSelection() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let repo = r.library.repository
        let a = try repo.create(title: "A", startedAt: date(0), localeIdentifier: nil, engines: [])
        let b = try repo.create(title: "B", startedAt: date(-100), localeIdentifier: nil, engines: [])
        r.library.reload()
        r.library.selection = a.id
        #expect(r.library.moveToTrash(id: b.id))
        #expect(r.library.selection == a.id)
    }

    @Test func liveMeetingCannotBeTrashed() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let doc = try r.library.beginLive(startedAt: date(0), localeIdentifier: nil, engines: [])
        #expect(!r.library.canMoveToTrash(id: doc.id))
        #expect(!r.library.moveToTrash(id: doc.id))
        #expect(FileManager.default.fileExists(atPath: doc.folder.path))
        #expect(r.library.selection == doc.id)
    }

    @Test func failureLeavesMeetingInPlace() throws {
        let r = try rig(failing: true)
        defer { r.dir.remove() }
        let a = try r.library.repository.create(title: "A", startedAt: date(0), localeIdentifier: nil, engines: [])
        r.library.reload()
        r.library.selection = a.id
        #expect(!r.library.moveToTrash(id: a.id))
        #expect(FileManager.default.fileExists(atPath: a.folder.path))
        #expect(r.library.summaries.map(\.id) == [a.id])
        #expect(r.library.selection == a.id)
    }

    @Test func refusesFoldersOutsideTheRoot() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let outside = r.dir.url.appendingPathComponent("elsewhere")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        let meta = MeetingMeta(
            title: "X", startedAt: date(0), endedAt: nil, localeIdentifier: nil, engines: [], streamOffsets: [:])
        #expect(!r.library.repository.moveToTrash(MeetingSummary(folder: outside, meta: meta)))
        #expect(FileManager.default.fileExists(atPath: outside.path))
    }

    @Test func oldFolderWithNotesStillLoads() throws {
        let r = try rig()
        defer { r.dir.remove() }
        let a = try r.library.repository.create(title: "A", startedAt: date(0), localeIdentifier: nil, engines: [])
        try Data("# old notes".utf8).write(to: a.folder.appendingPathComponent("notes.md"))
        let loaded = r.library.repository.load(a)
        #expect(loaded.summary.id == a.id)
        #expect(FileManager.default.fileExists(atPath: a.folder.appendingPathComponent("notes.md").path))
    }
}
