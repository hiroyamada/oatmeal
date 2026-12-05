import Testing

@testable import Oatmeal

struct MeetingTitleSanitizerTests {
    @Test(arguments: [
        ("Q3 Roadmap Planning", "Q3 Roadmap Planning"),
        ("\"Q3 Roadmap Planning\"", "Q3 Roadmap Planning"),
        ("“Q3 Roadmap Planning”", "Q3 Roadmap Planning"),
        ("`Q3 Roadmap Planning`", "Q3 Roadmap Planning"),
        ("Title: Q3 Roadmap Planning", "Q3 Roadmap Planning"),
        ("title: \"Q3 Roadmap Planning\"", "Q3 Roadmap Planning"),
        ("**Title:** Q3 Roadmap Planning", "Q3 Roadmap Planning"),
        ("# Q3 Roadmap Planning", "Q3 Roadmap Planning"),
        ("## **Q3 Roadmap Planning**", "Q3 Roadmap Planning"),
        ("Q3 Roadmap Planning.", "Q3 Roadmap Planning"),
        ("Q3 Roadmap Planning!", "Q3 Roadmap Planning"),
        ("\"Q3 Roadmap Planning.\"", "Q3 Roadmap Planning"),
        ("来週の予算会議。", "来週の予算会議"),
        ("  Q3   Roadmap \t Planning  ", "Q3 Roadmap Planning"),
        ("\n\nQ3 Roadmap\nSecond line\nThird", "Q3 Roadmap"),
        ("   \n  Sure thing\nignored", "Sure thing"),
    ])
    func cleansReply(raw: String, expected: String) {
        #expect(MeetingTitleSanitizer.sanitize(raw) == expected)
    }

    @Test(arguments: ["", "   \n ", "\"\"", "Title:", "Meeting", "meeting.", "\"MEETING\"", "# Meeting"])
    func rejectsEmptyAndDefault(raw: String) {
        #expect(MeetingTitleSanitizer.sanitize(raw) == nil)
    }

    @Test func overlongTitleIsCutAtWordBoundary() throws {
        let raw = Array(repeating: "planning", count: 30).joined(separator: " ")
        let result = try #require(MeetingTitleSanitizer.sanitize(raw))
        #expect(result.count <= MeetingTitleSanitizer.maxLength)
        #expect(result.hasSuffix("planning"))
        #expect(!result.hasSuffix(" "))
        #expect(raw.hasPrefix(result))
    }

    @Test func overlongTitleWithoutSpacesIsHardCut() throws {
        let result = try #require(MeetingTitleSanitizer.sanitize(String(repeating: "会", count: 200)))
        #expect(result.count == MeetingTitleSanitizer.maxLength)
    }
}
