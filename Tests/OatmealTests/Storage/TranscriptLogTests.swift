import Foundation
import Testing

@testable import Oatmeal

struct TranscriptLogTests {
    private func segment(_ text: String, start: Double, speaker: TranscriptSpeaker = .me) -> TranscriptSegment {
        TranscriptSegment(id: UUID(), speaker: speaker, text: text, start: start, end: start + 1, isFinal: true)
    }

    @Test func appendAndReloadRoundTrip() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let url = dir.url.appendingPathComponent("transcript.jsonl")
        let log = try TranscriptLog(url: url)
        let a = segment("hello \"world\"\nnext line", start: 1)
        let b = segment("hi", start: 0.5, speaker: .them)
        try await log.append(a)
        try await log.append(b)
        await log.close()

        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        #expect(lines.count == 2)  // embedded newline is escaped, so still one line per segment
        #expect(lines[0].contains("\"speaker\":\"me\""))

        let loaded = TranscriptLog.read(from: url)
        #expect(loaded == [b, a])  // ordered by start time
    }

    @Test func truncatedFinalLineIsSkipped() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let url = dir.url.appendingPathComponent("transcript.jsonl")
        let log = try TranscriptLog(url: url)
        let kept = segment("kept", start: 1)
        try await log.append(kept)
        try await log.append(segment("will be cut", start: 2))
        await log.close()

        // Simulate a crash mid-write: chop the last 20 bytes (no trailing newline, broken JSON).
        var data = try Data(contentsOf: url)
        data.removeLast(21)
        try data.write(to: url)

        #expect(TranscriptLog.read(from: url) == [kept])
    }

    @Test func garbageAndMissingFileAreTolerated() throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        #expect(TranscriptLog.read(from: dir.url.appendingPathComponent("nope.jsonl")).isEmpty)
        let url = dir.url.appendingPathComponent("t.jsonl")
        try Data("not json\n\n{\"x\":1}\n".utf8).write(to: url)
        #expect(TranscriptLog.read(from: url).isEmpty)
    }

    @Test func speakerKeysRoundTrip() {
        for speaker in [TranscriptSpeaker.me, .them, .speaker(3)] {
            #expect(TranscriptSpeaker(storageKey: speaker.storageKey) == speaker)
        }
        #expect(TranscriptSpeaker(storageKey: "bogus") == nil)
    }

    @MainActor
    @Test func persistenceWritesInOrderAndFlushesOnFinish() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let url = dir.url.appendingPathComponent("transcript.jsonl")
        let persistence = TranscriptPersistence(log: try TranscriptLog(url: url))
        let segments = (0..<50).map { segment("s\($0)", start: Double($0)) }
        for s in segments { persistence.submit(s) }
        await persistence.finish()
        #expect(TranscriptLog.read(from: url) == segments)
    }

    @MainActor
    @Test func storeNotifiesOnlyForFinalSegments() {
        let store = TranscriptStore()
        var finalized: [String] = []
        store.onSegmentFinalized = { finalized.append($0.text) }
        store.apply(TranscriptEvent(text: "hel", isFinal: false, start: 0, end: 1), speaker: .me)
        #expect(finalized.isEmpty)
        store.apply(TranscriptEvent(text: "hello", isFinal: true, start: 0, end: 1), speaker: .me)
        store.apply(TranscriptEvent(text: "  ", isFinal: true, start: 2, end: 3), speaker: .me)
        #expect(finalized == ["hello"])
    }
}
