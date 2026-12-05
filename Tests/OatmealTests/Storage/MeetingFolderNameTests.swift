import Foundation
import Testing

@testable import Oatmeal

struct MeetingFolderNameTests {
    @Test func sanitizesUnsafeCharacters() {
        #expect(MeetingFolderName.sanitize("a/b\\c:d") == "a b c d")
        #expect(MeetingFolderName.sanitize("  ..hidden \n name  ") == "hidden name")
        #expect(MeetingFolderName.sanitize("") == "Meeting")
        #expect(MeetingFolderName.sanitize("///") == "Meeting")
        #expect(MeetingFolderName.sanitize(String(repeating: "x", count: 200)).count == MeetingFolderName.maxTitleLength)
        #expect(MeetingFolderName.sanitize("週次 ミーティング") == "週次 ミーティング")
    }

    @Test func buildsAndParsesNames() throws {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.year = 2026
        components.month = 3
        components.day = 9
        components.hour = 14
        components.minute = 5
        let date = try #require(components.date)
        let name = MeetingFolderName.make(date: date, title: "Sync: team")
        #expect(name == "2026-03-09 1405 Sync team")
        let parsed = try #require(MeetingFolderName.parse(name))
        #expect(parsed.date == date)
        #expect(parsed.title == "Sync team")
        #expect(MeetingFolderName.parse("random folder") == nil)
        #expect(MeetingFolderName.parse("2026-03-09 1405") == nil)
    }
}
