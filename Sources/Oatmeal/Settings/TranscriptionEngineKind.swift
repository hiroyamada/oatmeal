import Foundation

/// Which speech-to-text engine transcribes a meeting.
enum TranscriptionEngineKind: String, CaseIterable, Identifiable, Sendable {
    case appleSpeech
    case deepgram

    static let `default`: TranscriptionEngineKind = .appleSpeech

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleSpeech: return "On this Mac (Apple Speech)"
        case .deepgram: return "Cloud — Deepgram Nova-3"
        }
    }

    /// Name recorded in `meta.json` under `engines`.
    var engineName: String {
        switch self {
        case .appleSpeech: return AppleSpeechEngine.name
        case .deepgram: return DeepgramEngine.name
        }
    }

    /// True when audio leaves the Mac.
    var isCloud: Bool { self == .deepgram }
}
