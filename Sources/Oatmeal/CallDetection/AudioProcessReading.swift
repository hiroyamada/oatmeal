import Foundation

/// Reads which processes are using the microphone right now. Implementations must be cheap and
/// callable off the main thread.
protocol AudioProcessReading: Sendable {
    func processesUsingInput() -> [AudioProcessSnapshot]
}
