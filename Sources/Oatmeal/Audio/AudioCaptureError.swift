import Foundation

/// Errors thrown by the audio capture sources.
enum AudioCaptureError: LocalizedError, Sendable {
    /// A Core Audio / AudioToolbox call failed.
    case coreAudio(operation: String, status: Int32)
    case unsupportedFormat(String)
    case permissionDenied(String)
    case alreadyRunning

    var errorDescription: String? {
        switch self {
        case let .coreAudio(operation, status):
            return "\(operation) failed (OSStatus \(status))."
        case let .unsupportedFormat(detail):
            return "Unsupported audio format: \(detail)"
        case let .permissionDenied(detail):
            return detail
        case .alreadyRunning:
            return "Capture is already running."
        }
    }
}
