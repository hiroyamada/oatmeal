import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct MeetingDocumentTests {
    private let neverFires: @Sendable (Duration) async throws -> Void = { _ in try await Task.sleep(for: .seconds(3600)) }

    private func makeDocument(_ dir: TempDirectory, live: Bool = false) throws -> (MeetingDocument, MeetingRepository) {
        let repo = MeetingRepository(root: dir.url)
        let summary = try repo.create(
            startedAt: Date(timeIntervalSince1970: 1_800_000_000), localeIdentifier: "en_US", engines: ["AppleSpeech"])
        let loaded = LoadedMeeting(summary: summary, segments: [], scratch: "")
        return (MeetingDocument(loaded: loaded, repository: repo, isLive: live, sleep: neverFires), repo)
    }

    @Test func scratchIsDebouncedUntilFlush() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let (doc, _) = try makeDocument(dir)
        let file = MeetingFiles.scratchURL(in: doc.folder)
        doc.scratch = "a"
        doc.scratch = "ab"
        #expect(!FileManager.default.fileExists(atPath: file.path))
        doc.flush()
        #expect(try String(contentsOf: file, encoding: .utf8) == "ab")
    }

    @Test func titleEditsAreSavedToMetaButKeepFolderName() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let (doc, _) = try makeDocument(dir)
        let folderName = doc.id
        doc.title = "Renamed"
        doc.flush()
        #expect(try MeetingMeta.read(from: doc.folder).title == "Renamed")
        #expect(doc.id == folderName)
    }

    @Test func finishWritesEndTimeOffsetsAndTranscript() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let (doc, repo) = try makeDocument(dir, live: true)
        let end = Date(timeIntervalSince1970: 1_800_000_600)
        let segment = TranscriptSegment(id: UUID(), speaker: .me, text: "x", start: 1, end: 2, isFinal: true)
        doc.scratch = "typed"
        doc.finish(segments: [segment], endedAt: end, streamOffsets: ["me": 0.5])
        #expect(!doc.isLive)
        let meta = try MeetingMeta.read(from: doc.folder)
        #expect(meta.endedAt == end)
        #expect(meta.streamOffsets == ["me": 0.5])
        #expect(repo.load(doc.summary).scratch == "typed")
    }

    @Test func libraryLifecycleLiveMeetingAppearsOnTopAndReloads() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let past = try repo.create(title: "Past", startedAt: Date(timeIntervalSince1970: 1_700_000_000), localeIdentifier: nil, engines: [])
        let library = MeetingLibrary(repository: repo)
        library.reload()
        #expect(library.summaries.map(\.id) == [past.id])

        let live = try library.beginLive(startedAt: Date(timeIntervalSince1970: 1_800_000_000), localeIdentifier: nil, engines: [])
        #expect(library.summaries.first?.id == live.id)
        #expect(library.document === live)
        #expect(library.selection == live.id)

        live.scratch = "during"
        library.selection = past.id
        #expect(library.document?.id == past.id)
        #expect(repo.load(live.summary).scratch == "during")  // switching away flushes

        library.finishLive(segments: [], endedAt: Date(timeIntervalSince1970: 1_800_000_100), streamOffsets: [:], captureStarted: true)
        #expect(library.live == nil)
        #expect(library.summaries.count == 2)
        #expect(library.summaries.first?.meta.endedAt != nil)
    }

    @Test func failedStartRemovesEmptyMeeting() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let library = MeetingLibrary(repository: repo)
        _ = try library.beginLive(startedAt: Date(), localeIdentifier: nil, engines: [])
        library.finishLive(segments: [], endedAt: Date(), streamOffsets: [:], captureStarted: false)
        #expect(repo.list().isEmpty)
        #expect(library.summaries.isEmpty)
        #expect(library.document == nil)
    }

    @Test func shortEmptyMeetingIsRemovedWithItsAudio() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let library = MeetingLibrary(repository: repo)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let live = try library.beginLive(startedAt: start, localeIdentifier: nil, engines: [])
        try Data([1, 2, 3]).write(to: live.folder.appendingPathComponent("me.m4a"))
        library.finishLive(segments: [], endedAt: start.addingTimeInterval(20), streamOffsets: [:], captureStarted: true)
        #expect(repo.list().isEmpty)
        #expect(library.summaries.isEmpty)
        #expect(library.document == nil)
    }

    @Test func shortMeetingWithScratchIsKept() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repo = MeetingRepository(root: dir.url)
        let library = MeetingLibrary(repository: repo)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let live = try library.beginLive(startedAt: start, localeIdentifier: nil, engines: [])
        live.scratch = "a note"
        library.finishLive(segments: [], endedAt: start.addingTimeInterval(20), streamOffsets: [:], captureStarted: true)
        #expect(repo.list().count == 1)
    }
}
