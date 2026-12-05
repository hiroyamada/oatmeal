import Foundation
import Testing

@testable import Oatmeal

struct MeetingMetaTests {
    @Test func roundTripAndFormat() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let meta = MeetingMeta(
            title: "Planning / Q1", startedAt: Date(timeIntervalSince1970: 1_800_000_000),
            endedAt: Date(timeIntervalSince1970: 1_800_003_600), localeIdentifier: "en_US", engines: ["AppleSpeech"],
            streamOffsets: ["me": 0.25, "them": 1.5])
        try meta.write(to: dir.url)
        #expect(try MeetingMeta.read(from: dir.url) == meta)

        let text = try String(contentsOf: MeetingFiles.metaURL(in: dir.url), encoding: .utf8)
        #expect(text.contains("\n"))  // pretty printed
        #expect(text.contains("\"startedAt\" : \"2027-01-15T08:00:00Z\""))
        #expect(text.contains("Planning / Q1"))  // slashes not escaped
        let keys = ["endedAt", "engines", "localeIdentifier", "startedAt", "streamOffsets", "title"]
        let positions = keys.compactMap { text.range(of: "\"\($0)\"")?.lowerBound }
        #expect(positions == positions.sorted())  // sorted keys
    }

    @Test func unfinishedMeetingHasNoEndDate() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let meta = MeetingMeta(
            title: "t", startedAt: Date(timeIntervalSince1970: 1_800_000_000), endedAt: nil, localeIdentifier: nil,
            engines: [], streamOffsets: [:])
        try meta.write(to: dir.url)
        #expect(try MeetingMeta.read(from: dir.url).endedAt == nil)
    }
}

struct MeetingMetaAttendeesTests {
    @Test func oldMetaWithoutAttendeesStillDecodes() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let json = """
            {"title":"t","startedAt":"2027-01-15T08:00:00Z","engines":[],"streamOffsets":{}}
            """
        try json.write(to: MeetingFiles.metaURL(in: dir.url), atomically: true, encoding: .utf8)
        let meta = try MeetingMeta.read(from: dir.url)
        #expect(meta.attendees == nil)
    }

    @Test func attendeesRoundTrip() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let meta = MeetingMeta(
            title: "t", startedAt: Date(timeIntervalSince1970: 1_800_000_000), endedAt: nil, localeIdentifier: nil,
            engines: [], streamOffsets: [:], attendees: ["Ana", "Ben"])
        try meta.write(to: dir.url)
        #expect(try MeetingMeta.read(from: dir.url).attendees == ["Ana", "Ben"])
    }
}
