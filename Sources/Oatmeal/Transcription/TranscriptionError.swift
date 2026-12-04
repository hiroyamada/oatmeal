import Foundation

enum TranscriptionError: LocalizedError, Sendable {
    case unavailable
    case noCompatibleAudioFormat
    case conversionFailed(String)
    case missingAPIKey
    case cloudFailed(String)

    var errorDescription: String? {
        switch self {
        case .unavailable: return "On-device speech transcription is not available on this Mac."
        case .noCompatibleAudioFormat: return "No audio format is compatible with the speech model."
        case let .conversionFailed(detail): return "Audio conversion failed: \(detail)"
        case .missingAPIKey:
            return "Deepgram is selected but no API key is saved. Add one in Settings > Transcription, or switch to on-device transcription."
        case let .cloudFailed(detail): return "Deepgram: \(detail)"
        }
    }
}
