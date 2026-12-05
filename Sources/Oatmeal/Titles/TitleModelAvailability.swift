/// Whether the title model can be used right now, and if not, why.
enum TitleModelAvailability: Equatable, Sendable {
    case available
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unavailable

    /// Text for tooltips and settings; nil when available.
    var explanation: String? {
        switch self {
        case .available: nil
        case .deviceNotEligible: "This Mac doesn't support Apple Intelligence"
        case .appleIntelligenceNotEnabled: "Turn on Apple Intelligence in System Settings"
        case .modelNotReady: "Apple Intelligence model is still downloading"
        case .unavailable: "The Apple Intelligence model is unavailable"
        }
    }
}

enum MeetingTitleError: Error, Equatable {
    case unavailable(TitleModelAvailability)
    case unsupportedLocale
    case emptyResult
}
