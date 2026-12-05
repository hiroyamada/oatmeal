import Foundation
import Testing

@testable import Oatmeal

struct RetranscriberTests {
    @Test func shiftsEachStreamByItsOffsetAndMergesByTime() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 3, offsets: [.me: 0.5, .them: 2.0])
        let engines = EngineQueue([FakeTranscriptionEngine(label: "me"), FakeTranscriptionEngine(label: "them")])
        let retranscriber = Retranscriber(makeEngine: { engines.next() })

        let segments = try await retranscriber.run(
            folder: dir.url, offsets: ["me": 0.5, "them": 2.0], locale: Locale(identifier: "en-US"), progress: { _ in })

        let me = segments.filter { $0.speaker == .me }
        let them = segments.filter { $0.speaker == .them }
        #expect(me.count >= 3 && them.count >= 3)
        #expect(me.first?.start == 0.5)  // engine time 0 + me offset
        #expect(them.first?.start == 2.0)
        #expect(segments.map(\.start) == segments.map(\.start).sorted())
        #expect(segments.allSatisfy { $0.isFinal })
    }

    @Test func reportsProgressUpToOne() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        await TestAudioFiles.record(into: dir.url, seconds: 2, offsets: [.me: 0])
        let values = LockedValues()
        let retranscriber = Retranscriber(makeEngine: { FakeTranscriptionEngine() })
        _ = try await retranscriber.run(
            folder: dir.url, offsets: [:], locale: Locale(identifier: "en-US"), progress: { values.add($0) })
        let all = values.all
        #expect(all.first == 0)
        #expect(all.last == 1)
        #expect(all == all.sorted())
    }

    @MainActor
    @Test func controllerRewritesTranscriptFileAndDocument() async throws {
        let dir = TempDirectory()
        defer { dir.remove() }
        let repository = MeetingRepository(root: dir.url)
        let summary = try repository.create(startedAt: Date(), localeIdentifier: "en_US", engines: ["Old"])
        await TestAudioFiles.record(into: summary.folder, seconds: 2, offsets: [.me: 1.0])
        try TranscriptLog.rewrite(
            [TranscriptSegment(id: UUID(), speaker: .them, text: "old", start: 0, end: 1, isFinal: true)],
            to: MeetingFiles.transcriptURL(in: summary.folder))
        let document = MeetingDocument(loaded: repository.load(summary), repository: repository)
        document.updateMeta { $0.streamOffsets = ["me": 1.0] }

        let controller = RetranscriptionController(
            models: nil, resolveLocale: { Locale(identifier: "en-US") }, engineName: "Fake",
            makeEngine: { FakeTranscriptionEngine(label: "new") })
        await controller.run(on: document)

        #expect(controller.state == .idle)
        #expect(document.segments.first?.text == "new 0")
        #expect(document.segments.first?.start == 1.0)
        let onDisk = TranscriptLog.read(from: MeetingFiles.transcriptURL(in: summary.folder))
        #expect(onDisk.map(\.text) == document.segments.map(\.text))
        #expect(document.meta.engines.contains("Fake"))
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: summary.folder.path)
        #expect(!leftovers.contains { $0.contains(".tmp") || $0.hasPrefix(".") && $0.contains("transcript") })
    }
}

final class LockedValues: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Double] = []
    func add(_ value: Double) { lock.withLock { values.append(value) } }
    var all: [Double] { lock.withLock { values } }
}
