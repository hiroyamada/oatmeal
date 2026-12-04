/// Who spoke a transcript segment.
enum TranscriptSpeaker: Hashable, Sendable {
    case me
    case them
    case speaker(Int)

    var label: String {
        switch self {
        case .me: return "Me"
        case .them: return "Them"
        case let .speaker(number): return "Speaker \(number)"
        }
    }
}
