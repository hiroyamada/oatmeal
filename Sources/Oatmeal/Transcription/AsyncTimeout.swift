/// Runs an async operation with a deadline without waiting for the operation to honor cancellation.
enum AsyncTimeout {
    /// Returns true if `operation` finished before `timeout`, false if the deadline passed first.
    /// On timeout the operation keeps running in the background; the caller decides how to abort it.
    static func run(_ timeout: Duration, _ operation: @escaping @Sendable () async -> Void) async -> Bool {
        let (results, continuation) = AsyncStream.makeStream(of: Bool.self)
        let work = Task {
            await operation()
            continuation.yield(true)
        }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            continuation.yield(false)
        }
        var iterator = results.makeAsyncIterator()
        let finished = await iterator.next() ?? false
        continuation.finish()
        timer.cancel()
        _ = work
        return finished
    }
}
