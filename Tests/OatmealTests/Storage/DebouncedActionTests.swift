import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct DebouncedActionTests {
    /// Sleeps (cancellably) for an hour, so only `flush()` can trigger the action.
    private static let neverFires: @Sendable (Duration) async throws -> Void = { _ in
        try await Task.sleep(for: .seconds(3600))
    }

    @Test func rapidSchedulesCoalesceAndFlushRunsOnce() {
        var count = 0
        let action = DebouncedAction(delay: .seconds(1), sleep: Self.neverFires) { count += 1 }
        action.schedule()
        action.schedule()
        action.schedule()
        #expect(count == 0)
        #expect(action.isPending)
        action.flush()
        #expect(count == 1)
        #expect(!action.isPending)
        action.flush()
        #expect(count == 1)
    }

    @Test func firesAfterDelay() async {
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        let action = DebouncedAction(delay: .milliseconds(1), sleep: { _ in }) { continuation.yield() }
        action.schedule()
        for await _ in stream { break }
        #expect(!action.isPending)
    }

    @Test func realDelayFiresOnce() async throws {
        var count = 0
        let action = DebouncedAction(delay: .milliseconds(30)) { count += 1 }
        action.schedule()
        action.schedule()
        try await Task.sleep(for: .milliseconds(300))
        #expect(count == 1)
    }
}
