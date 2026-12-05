import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct MeetingTitlerTests {
    private final class Titles {
        var values: [String: String]
        var enabled = true
        init(_ values: [String: String]) { self.values = values }
    }

    private struct Boom: Error {}

    private let content = MeetingTitleInput(
        lines: [.init(speaker: "Me", text: "Let's review the budget for next quarter and the hiring plan")], scratch: "",
        localeIdentifier: "en_US")

    private let tooShort = MeetingTitleInput(
        lines: [.init(speaker: "Me", text: "Hello, Granola.")], scratch: "", localeIdentifier: "en_US")

    private func makeTitler(_ generator: FakeMeetingTitleGenerator, _ titles: Titles) -> MeetingTitler {
        MeetingTitler(
            generator: generator, isEnabled: { titles.enabled }, currentTitle: { titles.values[$0] },
            setTitle: { titles.values[$0] = $1 })
    }

    @Test func appliesTitleWhenDefaultAndHasContent() async {
        let titles = Titles(["m": "Meeting"])
        let generator = FakeMeetingTitleGenerator(reply: .success("\"Budget Review.\""))
        await makeTitler(generator, titles).autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Budget Review")
        #expect(await generator.inputs == [content])
    }

    @Test func scratchAloneIsContent() async {
        let titles = Titles(["m": "Meeting"])
        let input = MeetingTitleInput(
            lines: [], scratch: "budget review, hiring plan, next quarter roadmap, offsite", localeIdentifier: nil)
        await makeTitler(FakeMeetingTitleGenerator(), titles).autoTitle(meetingID: "m", input: input)
        #expect(titles.values["m"] == "Budget Review")
    }

    @Test func noContentLeavesTitleAndSkipsModel() async {
        let titles = Titles(["m": "Meeting"])
        let generator = FakeMeetingTitleGenerator()
        let empty = MeetingTitleInput(lines: [], scratch: "  ", localeIdentifier: nil)
        await makeTitler(generator, titles).autoTitle(meetingID: "m", input: empty)
        #expect(titles.values["m"] == "Meeting")
        #expect(await generator.inputs.isEmpty)
    }

    @Test func tooLittleTextSkipsAutoTitleButManualSuggestWorks() async {
        let titles = Titles(["m": "Meeting"])
        let generator = FakeMeetingTitleGenerator()
        let titler = makeTitler(generator, titles)
        await titler.autoTitle(meetingID: "m", input: tooShort)
        #expect(titles.values["m"] == "Meeting")
        #expect(await generator.inputs.isEmpty)
        #expect(await titler.suggestTitle(meetingID: "m", input: tooShort))
        #expect(titles.values["m"] == "Budget Review")
        #expect(await generator.inputs == [tooShort])
    }

    @Test func nonDefaultTitleIsKept() async {
        let titles = Titles(["m": "Weekly sync"])
        let generator = FakeMeetingTitleGenerator()
        await makeTitler(generator, titles).autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Weekly sync")
        #expect(await generator.inputs.isEmpty)
    }

    @Test func settingOffSkipsEverything() async {
        let titles = Titles(["m": "Meeting"])
        titles.enabled = false
        let generator = FakeMeetingTitleGenerator()
        await makeTitler(generator, titles).autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Meeting")
        #expect(await generator.inputs.isEmpty)
    }

    @Test func renamedWhileGeneratingIsNotOverwritten() async {
        let titles = Titles(["m": "Meeting"])
        let generator = FakeMeetingTitleGenerator()
        await generator.setBeforeReply { @MainActor in titles.values["m"] = "My own name" }
        await makeTitler(generator, titles).autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "My own name")
    }

    @Test(arguments: [TitleModelAvailability.modelNotReady, .appleIntelligenceNotEnabled, .deviceNotEligible])
    func unavailableModelLeavesTitleUntouched(state: TitleModelAvailability) async {
        let titles = Titles(["m": "Meeting"])
        let generator = FakeMeetingTitleGenerator(availability: state)
        let titler = makeTitler(generator, titles)
        await titler.autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Meeting")
        #expect(await generator.inputs.isEmpty)
        #expect(titler.availability == state)
        #expect(titler.availability.explanation != nil)
    }

    @Test func generatorErrorLeavesTitleUntouched() async {
        let titles = Titles(["m": "Meeting"])
        await makeTitler(FakeMeetingTitleGenerator(reply: .failure(Boom())), titles)
            .autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Meeting")
    }

    @Test func unusableReplyLeavesTitleUntouched() async {
        let titles = Titles(["m": "Meeting"])
        await makeTitler(FakeMeetingTitleGenerator(reply: .success("Meeting.")), titles)
            .autoTitle(meetingID: "m", input: content)
        #expect(titles.values["m"] == "Meeting")
    }

    @Test func manualSuggestReplacesAnyTitleAndClearsRunning() async {
        let titles = Titles(["m": "Weekly sync"])
        let titler = makeTitler(FakeMeetingTitleGenerator(), titles)
        let changed = await titler.suggestTitle(meetingID: "m", input: content)
        #expect(changed)
        #expect(titles.values["m"] == "Budget Review")
        #expect(titler.running.isEmpty)
    }

    @Test func manualSuggestWhenUnavailableDoesNothing() async {
        let titles = Titles(["m": "Weekly sync"])
        let titler = makeTitler(FakeMeetingTitleGenerator(availability: .modelNotReady), titles)
        #expect(await titler.suggestTitle(meetingID: "m", input: content) == false)
        #expect(titles.values["m"] == "Weekly sync")
    }

    @Test func libraryAppliesTitleToMetaAndSidebar() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let library = MeetingLibrary(repository: MeetingRepository(root: dir.url))
        let first = try library.beginLive(startedAt: Date(timeIntervalSince1970: 1_800_000_000), localeIdentifier: nil, engines: [])
        let kept = library.finishLive(
            segments: [TranscriptSegment(id: .init(), speaker: .me, text: "hi", start: 0, end: 1, isFinal: true)],
            endedAt: Date(timeIntervalSince1970: 1_800_000_100), streamOffsets: [:], captureStarted: true)
        #expect(kept?.id == first.id)
        library.setTitle("Budget Review", id: first.id)
        #expect(library.currentTitle(id: first.id) == "Budget Review")
        #expect(library.summaries.first?.meta.title == "Budget Review")
        #expect(try MeetingMeta.read(from: first.folder).title == "Budget Review")
        // Not the open document: written straight to meta.json.
        library.selection = nil
        library.setTitle("Other", id: first.id)
        #expect(try MeetingMeta.read(from: first.folder).title == "Other")
        #expect(library.summaries.first?.meta.title == "Other")
    }
}
