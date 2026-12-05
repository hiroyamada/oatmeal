import Foundation
import os

/// Feeds finalized segments to a `TranscriptLog` in order, off the main actor.
@MainActor
final class TranscriptPersistence {
    private let log: TranscriptLog
    private let continuation: AsyncStream<TranscriptSegment>.Continuation
    private let writer: Task<Void, Never>

    init(log: TranscriptLog) {
        self.log = log
        let (stream, continuation) = AsyncStream.makeStream(of: TranscriptSegment.self)
        self.continuation = continuation
        let logger = Logger(category: "Storage")
        writer = Task {
            for await segment in stream {
                do {
                    try await log.append(segment)
                } catch {
                    logger.error("Failed to append transcript segment: \(error.localizedDescription)")
                }
            }
        }
    }

    func submit(_ segment: TranscriptSegment) {
        continuation.yield(segment)
    }

    /// Writes everything submitted so far and closes the file.
    func finish() async {
        continuation.finish()
        await writer.value
        await log.close()
    }
}
