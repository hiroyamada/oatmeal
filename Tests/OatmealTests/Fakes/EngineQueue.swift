import Synchronization

@testable import Oatmeal

/// Hands out pre-built engines in order (first request = mic, second = system).
final class EngineQueue: Sendable {
    private let engines: Mutex<[any TranscriptionEngine]>

    init(_ engines: [any TranscriptionEngine]) {
        self.engines = Mutex(engines)
    }

    func next() -> any TranscriptionEngine {
        engines.withLock { $0.isEmpty ? FakeTranscriptionEngine() : $0.removeFirst() }
    }
}
