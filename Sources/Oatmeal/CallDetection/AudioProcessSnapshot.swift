import Foundation

/// One process that Core Audio reports as currently capturing input (using a microphone).
struct AudioProcessSnapshot: Equatable, Sendable {
    let bundleID: String
    let pid: Int32
}
