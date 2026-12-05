extension TranscriptSpeaker {
    /// Stable string used in `transcript.jsonl`: "me", "them" or "speaker:<n>".
    var storageKey: String {
        switch self {
        case .me: return "me"
        case .them: return "them"
        case let .speaker(number): return "speaker:\(number)"
        }
    }

    init?(storageKey: String) {
        switch storageKey {
        case "me": self = .me
        case "them": self = .them
        default:
            guard storageKey.hasPrefix("speaker:"), let number = Int(storageKey.dropFirst("speaker:".count)) else {
                return nil
            }
            self = .speaker(number)
        }
    }
}
