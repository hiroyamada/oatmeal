import Foundation
import Testing

@testable import Oatmeal

struct RetentionSweeperTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeMeeting(root: URL, name: String, daysAgo: Double) throws -> URL {
        let folder = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let meta = MeetingMeta(
            title: name, startedAt: now.addingTimeInterval(-daysAgo * 86_400), endedAt: nil, localeIdentifier: nil,
            engines: [], streamOffsets: [:])
        try meta.write(to: folder)
        for file in ["me.m4a", "them.m4a", "transcript.jsonl", "scratch.md", "notes.md", "other.m4a"] {
            try Data("x".utf8).write(to: folder.appendingPathComponent(file))
        }
        return folder
    }

    private func names(_ folder: URL) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
    }

    @Test func thirtyDaysDeletesOnlyOldAudio() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let old = try makeMeeting(root: dir.url, name: "old", daysAgo: 31)
        let recent = try makeMeeting(root: dir.url, name: "recent", daysAgo: 29)

        let now = now
        let deleted = RetentionSweeper(root: dir.url, now: { now }).sweep(retention: .thirtyDays)
        #expect(deleted.count == 2)
        #expect(try names(old) == ["meta.json", "transcript.jsonl", "scratch.md", "notes.md", "other.m4a"])
        #expect(try names(recent).count == 7)
    }

    @Test func neverAndForeverDeleteNothing() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let old = try makeMeeting(root: dir.url, name: "old", daysAgo: 400)
        let now = now
        let sweeper = RetentionSweeper(root: dir.url, now: { now })
        #expect(sweeper.sweep(retention: .forever).isEmpty)
        // "never" only means no audio is recorded; the sweeper does not delete existing files.
        #expect(sweeper.sweep(retention: .never).isEmpty)
        #expect(try names(old).count == 7)
    }

    @Test func ignoresFoldersWithoutMetaAndFilesAtTheRoot() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let noMeta = dir.url.appendingPathComponent("no meta", isDirectory: true)
        try FileManager.default.createDirectory(at: noMeta, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: noMeta.appendingPathComponent("me.m4a"))
        try Data("x".utf8).write(to: dir.url.appendingPathComponent("me.m4a"))

        let now = now
        #expect(RetentionSweeper(root: dir.url, now: { now }).sweep(retention: .thirtyDays).isEmpty)
        #expect(FileManager.default.fileExists(atPath: noMeta.appendingPathComponent("me.m4a").path))
        #expect(FileManager.default.fileExists(atPath: dir.url.appendingPathComponent("me.m4a").path))
    }

    @Test func doesNotFollowSymlinkedFolders() throws {
        let dir = TempDirectory()
        let outside = TempDirectory()
        defer {
            dir.remove()
            outside.remove()
        }
        let target = try makeMeeting(root: outside.url, name: "elsewhere", daysAgo: 100)
        try FileManager.default.createSymbolicLink(
            at: dir.url.appendingPathComponent("link"), withDestinationURL: target)
        let now = now
        #expect(RetentionSweeper(root: dir.url, now: { now }).sweep(retention: .thirtyDays).isEmpty)
        #expect(try names(target).count == 7)
    }
}
