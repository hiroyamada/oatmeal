import Foundation

/// Builds the streaming URL for Deepgram's `/v1/listen` endpoint. Pure; no network.
struct DeepgramQuery: Equatable, Sendable {
    static let model = "nova-3"
    static let sampleRate = 16_000
    static let endpoint = "wss://api.deepgram.com/v1/listen"

    /// Regional variants Deepgram accepts as-is; every other locale is sent as its bare language code (ja-JP -> ja).
    private static let regionalLanguages: Set<String> = [
        "en-US", "en-AU", "en-GB", "en-IN", "en-NZ", "es-419", "fr-CA", "pt-BR", "pt-PT", "de-CH", "nl-BE", "zh-CN", "zh-TW",
    ]

    let language: String
    var endpointingMilliseconds = 300

    init(locale: Locale) {
        language = Self.languageCode(for: locale)
    }

    static func languageCode(for locale: Locale) -> String {
        let code = locale.language.languageCode?.identifier ?? "en"
        if let region = locale.region?.identifier, regionalLanguages.contains("\(code)-\(region)") {
            return "\(code)-\(region)"
        }
        return code
    }

    var items: [URLQueryItem] {
        [
            URLQueryItem(name: "model", value: Self.model),
            URLQueryItem(name: "encoding", value: "linear16"),
            URLQueryItem(name: "sample_rate", value: String(Self.sampleRate)),
            URLQueryItem(name: "channels", value: "1"),
            URLQueryItem(name: "interim_results", value: "true"),
            URLQueryItem(name: "punctuate", value: "true"),
            URLQueryItem(name: "smart_format", value: "true"),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "endpointing", value: String(endpointingMilliseconds)),
        ]
    }

    func url() throws -> URL {
        guard var components = URLComponents(string: Self.endpoint) else {
            throw TranscriptionError.cloudFailed("invalid endpoint")
        }
        components.queryItems = items
        guard let url = components.url else { throw TranscriptionError.cloudFailed("could not build the request URL") }
        return url
    }
}
