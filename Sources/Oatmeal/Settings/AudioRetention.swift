/// How long meeting audio (me.m4a / them.m4a) is kept. Transcripts and scratch notes are always kept.
enum AudioRetention: String, CaseIterable, Identifiable, Sendable {
    case never
    case thirtyDays
    case forever

    static let `default`: AudioRetention = .forever

    var id: String { rawValue }

    var label: String {
        switch self {
        case .never: return "Never (text only)"
        case .thirtyDays: return "30 days"
        case .forever: return "Forever"
        }
    }
}
