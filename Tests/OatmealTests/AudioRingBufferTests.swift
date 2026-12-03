import Testing

@testable import Oatmeal

struct AudioRingBufferTests {
    private func read(_ ring: AudioRingBuffer, max: Int) -> [Float] {
        var out = [Float](repeating: 0, count: max)
        let count = out.withUnsafeMutableBufferPointer { pointer in
            guard let base = pointer.baseAddress else { return 0 }
            return ring.read(into: base, maxCount: max)
        }
        return Array(out.prefix(count))
    }

    private func write(_ ring: AudioRingBuffer, _ values: [Float]) -> Int {
        values.withUnsafeBufferPointer { pointer in
            guard let base = pointer.baseAddress else { return 0 }
            return ring.write(from: base, count: values.count)
        }
    }

    @Test func writeThenRead() {
        let ring = AudioRingBuffer(capacity: 8)
        #expect(write(ring, [1, 2, 3]) == 3)
        #expect(ring.availableToRead == 3)
        #expect(read(ring, max: 8) == [1, 2, 3])
        #expect(ring.availableToRead == 0)
    }

    @Test func wrapsAround() {
        let ring = AudioRingBuffer(capacity: 4)
        _ = write(ring, [1, 2, 3])
        #expect(read(ring, max: 2) == [1, 2])
        #expect(write(ring, [4, 5, 6]) == 3)
        #expect(read(ring, max: 8) == [3, 4, 5, 6])
    }

    @Test func overflowDropsNewest() {
        let ring = AudioRingBuffer(capacity: 4)
        #expect(write(ring, [1, 2, 3, 4, 5, 6]) == 4)
        #expect(ring.droppedSampleCount == 2)
        #expect(read(ring, max: 8) == [1, 2, 3, 4])
    }

    @Test func closureWriteProducesSamples() {
        let ring = AudioRingBuffer(capacity: 8)
        ring.write(count: 3) { Float($0) * 2 }
        #expect(read(ring, max: 8) == [0, 2, 4])
    }

    @Test func readFromEmptyReturnsNothing() {
        #expect(read(AudioRingBuffer(capacity: 4), max: 4).isEmpty)
    }
}
