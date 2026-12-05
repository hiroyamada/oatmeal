import Testing

@testable import Oatmeal

struct MeetingTitlePromptTests {
    private func input(lines: [(String, String)] = [], scratch: String = "") -> MeetingTitleInput {
        MeetingTitleInput(
            lines: lines.map { .init(speaker: $0.0, text: $0.1) }, scratch: scratch, localeIdentifier: "en_US")
    }

    @Test func labelsAndOrderAreKept() {
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: [("Me", "Hello"), ("Them", "Hi there")]))
        let me = prompt.range(of: "Me: Hello")
        let them = prompt.range(of: "Them: Hi there")
        #expect(me != nil && them != nil)
        if let me, let them { #expect(me.lowerBound < them.lowerBound) }
    }

    @Test func scratchIsTrimmedAndCapped() {
        let long = String(repeating: "a", count: 5000)
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: [("Me", "x")], scratch: "  \n" + long + "\n "))
        #expect(prompt.contains("Notes typed by the user:"))
        #expect(!prompt.contains(String(repeating: "a", count: MeetingTitlePrompt.scratchBudget + 1)))
        #expect(prompt.contains(String(repeating: "a", count: MeetingTitlePrompt.scratchBudget)))
    }

    @Test func emptyScratchOmitsItsSection() {
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: [("Me", "x")], scratch: "  "))
        #expect(!prompt.contains("Notes typed by the user"))
    }

    @Test func shortTranscriptIsIncludedWhole() {
        let lines = (0..<20).map { ("Me", "line \($0)") }
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: lines))
        #expect(prompt.contains("Me: line 0"))
        #expect(prompt.contains("Me: line 19"))
        #expect(!prompt.contains("[...]"))
    }

    @Test func longTranscriptStaysWithinBudgetAndPrefersTheStart() {
        let lines = (0..<2000).map { ("Them", "sentence number \($0) with some filler words") }
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: lines, scratch: "agenda"))
        #expect(prompt.count <= MeetingTitlePrompt.totalBudget)
        #expect(prompt.contains("sentence number 0 "))
        #expect(prompt.contains("sentence number 20 "))
        #expect(prompt.contains("[...]"))
        #expect(!prompt.contains("sentence number 1999 "))
        // Includes a slice from the middle of the remainder, after the head.
        let middle = prompt.components(separatedBy: "[...]\n").last ?? ""
        #expect(middle.contains("sentence number 1"))
        #expect(!middle.contains("sentence number 0 "))
    }

    @Test func singleHugeLineIsCapped() {
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: [("Me", String(repeating: "word ", count: 5000))]))
        #expect(prompt.count < MeetingTitlePrompt.maxLineLength + 100)
    }

    @Test func instructionsMentionTheRules() {
        let text = MeetingTitlePrompt.instructions
        #expect(text.contains("3-7 words"))
        #expect(text.contains("title only"))
        #expect(text.contains("Use only topics that are actually discussed."))
    }

    @Test func languageNameFromLocale() {
        #expect(MeetingTitlePrompt.languageName(for: localized("en_GB")) == "English")
        #expect(MeetingTitlePrompt.languageName(for: localized("ja_JP")) == "Japanese")
    }

    @Test func languageNameIsDetectedWithoutLocale() {
        let japanese = MeetingTitleInput(
            lines: [.init(speaker: "Me", text: "今日は来週の予算について話し合いましょう。")], scratch: "", localeIdentifier: nil)
        #expect(MeetingTitlePrompt.languageName(for: japanese) == "Japanese")
    }

    @Test func promptEndsWithTheLanguageLine() {
        let prompt = MeetingTitlePrompt.prompt(for: localized("ja_JP"))
        #expect(prompt.hasSuffix("\n\nWrite the title in Japanese."))
    }

    @Test func languageLineStaysWithinBudget() {
        let lines = (0..<2000).map { ("Them", "sentence number \($0) with some filler words") }
        let prompt = MeetingTitlePrompt.prompt(for: input(lines: lines))
        #expect(prompt.count <= MeetingTitlePrompt.totalBudget)
        #expect(prompt.hasSuffix("Write the title in English."))
    }

    @Test func autoTitleNeedsEnoughText() {
        #expect(!input(lines: [("Me", "Hello, Granola.")]).hasEnoughForAutoTitle)
        let exchange = input(lines: [
            ("Me", "Let's review the budget for next quarter."), ("Them", "Sure, marketing needs more headroom.")])
        #expect(exchange.hasEnoughForAutoTitle)
    }

    private func localized(_ locale: String) -> MeetingTitleInput {
        MeetingTitleInput(lines: [.init(speaker: "Me", text: "Hello")], scratch: "", localeIdentifier: locale)
    }

    @Test func inputFromSegmentsKeepsFinalNonEmptyOnly() {
        let segments = [
            TranscriptSegment(id: .init(), speaker: .me, text: " Hi ", start: 0, end: 1, isFinal: true),
            TranscriptSegment(id: .init(), speaker: .them, text: "volatile", start: 1, end: 2, isFinal: false),
            TranscriptSegment(id: .init(), speaker: .them, text: "  ", start: 2, end: 3, isFinal: true),
            TranscriptSegment(id: .init(), speaker: .speaker(2), text: "Yo", start: 3, end: 4, isFinal: true),
        ]
        let result = MeetingTitleInput(segments: segments, scratch: "", localeIdentifier: nil)
        #expect(result.lines == [.init(speaker: "Me", text: "Hi"), .init(speaker: "Speaker 2", text: "Yo")])
        #expect(result.hasContent)
        #expect(!MeetingTitleInput(lines: [], scratch: " \n", localeIdentifier: nil).hasContent)
    }
}
