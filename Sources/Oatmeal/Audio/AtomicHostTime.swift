import Synchronization

/// Lock-free holder for the latest host time, written by the IOProc and read by the consumer.
/// `Atomic` is `Sendable`, so this class is `Sendable` without further justification.
final class AtomicHostTime: Sendable {
    private let value = Atomic<UInt64>(0)

    func store(_ hostTime: UInt64) {
        value.store(hostTime, ordering: .relaxed)
    }

    func load() -> UInt64 {
        value.load(ordering: .relaxed)
    }
}
