import Foundation
import Speech

extension SpeechTranscriber {
    /// The one configuration used everywhere: volatile results plus audio time ranges.
    static func oatmeal(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(
            locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults],
            attributeOptions: [.audioTimeRange])
    }
}
