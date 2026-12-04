import Foundation

@testable import Oatmeal

/// Emits one final event per fed chunk ("<label> <n>", start n, end n+1 on its own stream timeline).
actor FakeTranscriptionEngine: TranscriptionEngine {
    private let label: String
    private let failOnStart: Bool
    private var continuation: AsyncStream<TranscriptEvent>.Continuation?
    private(set) var fedHostTimes: [UInt64] = []
    private(set) var startedLocale: Locale?
    private(set) var finishCount = 0

    init(label: String = "chunk", failOnStart: Bool = false) {
        self.label = label
        self.failOnStart = failOnStart
    }

    func start(locale: Locale) async throws -> AsyncStream<TranscriptEvent> {
        if failOnStart { throw FakeAudioSourceError() }
        startedLocale = locale
        let (stream, continuation) = AsyncStream.makeStream(of: TranscriptEvent.self)
        self.continuation = continuation
        return stream
    }

    func feed(_ chunk: AudioChunk) async {
        let index = Double(fedHostTimes.count)
        fedHostTimes.append(chunk.hostTime)
        continuation?.yield(TranscriptEvent(text: "\(label) \(Int(index))", isFinal: true, start: index, end: index + 1))
    }

    func finish() async {
        finishCount += 1
        continuation?.finish()
        continuation = nil
    }
}
