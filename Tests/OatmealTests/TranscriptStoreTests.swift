import Testing

@testable import Oatmeal

@MainActor
struct TranscriptStoreTests {
    private func event(_ text: String, final: Bool, start: Double, end: Double? = nil) -> TranscriptEvent {
        TranscriptEvent(text: text, isFinal: final, start: start, end: end ?? start + 1)
    }

    @Test func ordersSegmentsFromBothStreamsByStartTime() {
        let store = TranscriptStore()
        store.apply(event("b", final: true, start: 5), speaker: .them)
        store.apply(event("a", final: true, start: 1), speaker: .me)
        store.apply(event("c", final: true, start: 9), speaker: .me)
        #expect(store.segments.map(\.text) == ["a", "b", "c"])
        #expect(store.segments.map(\.speaker) == [.me, .them, .me])
    }

    @Test func volatileTextIsReplacedByNextResultOfSameStream() {
        let store = TranscriptStore()
        store.apply(event("hel", final: false, start: 0), speaker: .me)
        let id = store.segments.first?.id
        store.apply(event("hello wor", final: false, start: 0), speaker: .me)
        #expect(store.segments.count == 1)
        #expect(store.segments.first?.id == id)
        store.apply(event("hello world", final: true, start: 0), speaker: .me)
        #expect(store.segments.count == 1)
        #expect(store.segments.first?.text == "hello world")
        #expect(store.segments.first?.isFinal == true)
        #expect(store.segments.first?.id == id)
    }

    @Test func volatileInOneStreamDoesNotReplaceOtherStream() {
        let store = TranscriptStore()
        store.apply(event("mine", final: false, start: 0), speaker: .me)
        store.apply(event("theirs", final: false, start: 1), speaker: .them)
        store.apply(event("mine final", final: true, start: 0), speaker: .me)
        #expect(store.segments.map(\.text) == ["mine final", "theirs"])
        #expect(store.segments.map(\.isFinal) == [true, false])
    }

    @Test func finalSegmentsAreKeptWhenNewVolatileArrives() {
        let store = TranscriptStore()
        store.apply(event("one", final: true, start: 0), speaker: .me)
        store.apply(event("tw", final: false, start: 2), speaker: .me)
        store.apply(event("two", final: true, start: 2), speaker: .me)
        store.apply(event("thr", final: false, start: 4), speaker: .me)
        #expect(store.segments.map(\.text) == ["one", "two", "thr"])
    }

    @Test func emptyResultClearsVolatileAndAddsNothing() {
        let store = TranscriptStore()
        store.apply(event("hmm", final: false, start: 0), speaker: .them)
        store.apply(event("  ", final: true, start: 0), speaker: .them)
        #expect(store.segments.isEmpty)
    }

    @Test func resetClearsEverything() {
        let store = TranscriptStore()
        store.apply(event("x", final: true, start: 0), speaker: .me)
        store.reset()
        #expect(store.segments.isEmpty)
    }
}
