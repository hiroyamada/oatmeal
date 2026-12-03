import Synchronization

/// Preallocated, lock-free single-producer/single-consumer ring buffer of `Float` samples.
///
/// Safe to use from a real-time thread: neither `write` nor `read` allocates, locks, or uses
/// Swift concurrency.
///
/// Overflow policy: when the buffer is full, **the newest samples are dropped** (the producer
/// never touches the read index, which is what keeps it lock-free). The number of dropped
/// samples is available via `droppedSampleCount`.
///
/// `@unchecked Sendable` justification: exactly one thread calls `write` (the producer) and
/// exactly one thread calls `read`/`availableToRead` (the consumer) at a time. The producer
/// only writes the slots between the write and read indices that the consumer has already
/// released, and publishes them with a release store on `writeIndex`; the consumer acquires
/// `writeIndex` before reading them, and releases slots with a release store on `readIndex`.
/// So no slot is ever accessed by both sides at once. `storage` is allocated once and never changes.
final class AudioRingBuffer: @unchecked Sendable {
    let capacity: Int
    private let storage: UnsafeMutablePointer<Float>
    /// Monotonically increasing count of samples written / read (slot = count % capacity).
    private let writeIndex = Atomic<Int>(0)
    private let readIndex = Atomic<Int>(0)
    private let dropped = Atomic<Int>(0)

    init(capacity: Int) {
        let size = max(1, capacity)
        self.capacity = size
        storage = UnsafeMutablePointer<Float>.allocate(capacity: size)
        storage.initialize(repeating: 0, count: size)
    }

    deinit {
        storage.deallocate()
    }

    /// Total samples dropped because the buffer was full.
    var droppedSampleCount: Int { dropped.load(ordering: .relaxed) }

    /// Samples currently readable. Call from the consumer.
    var availableToRead: Int {
        writeIndex.load(ordering: .acquiring) - readIndex.load(ordering: .relaxed)
    }

    /// Producer: writes up to `count` samples, where sample `i` is `sample(i)`. Returns how many
    /// were written; the rest are dropped (newest dropped). The closure must itself be real-time safe.
    @discardableResult
    func write(count: Int, sample: (Int) -> Float) -> Int {
        guard count > 0 else { return 0 }
        let write = writeIndex.load(ordering: .relaxed)
        let read = readIndex.load(ordering: .acquiring)
        let free = max(0, capacity - (write - read))
        let accepted = min(count, free)
        if accepted < count {
            _ = dropped.wrappingAdd(count - accepted, ordering: .relaxed)
        }
        var position = write % capacity
        for index in 0..<accepted {
            storage[position] = sample(index)
            position += 1
            if position == capacity { position = 0 }
        }
        writeIndex.store(write + accepted, ordering: .releasing)
        return accepted
    }

    /// Producer: writes `count` samples from `source`. Returns how many were written.
    @discardableResult
    func write(from source: UnsafePointer<Float>, count: Int) -> Int {
        write(count: count) { source[$0] }
    }

    /// Consumer: reads up to `maxCount` samples into `destination`. Returns how many were read.
    func read(into destination: UnsafeMutablePointer<Float>, maxCount: Int) -> Int {
        guard maxCount > 0 else { return 0 }
        let read = readIndex.load(ordering: .relaxed)
        let write = writeIndex.load(ordering: .acquiring)
        let count = min(maxCount, write - read)
        guard count > 0 else { return 0 }
        let start = read % capacity
        let firstPart = min(count, capacity - start)
        destination.update(from: storage + start, count: firstPart)
        if firstPart < count {
            (destination + firstPart).update(from: storage, count: count - firstPart)
        }
        readIndex.store(read + count, ordering: .releasing)
        return count
    }
}
