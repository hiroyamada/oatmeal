import Foundation

/// One decoded websocket message from Deepgram. Pure; no network.
enum DeepgramMessage: Equatable, Sendable {
    case transcript(TranscriptEvent)
    /// Metadata, SpeechStarted, UtteranceEnd, empty transcripts, unparseable messages.
    case ignored
    case error(String)

    static func decode(_ data: Data) -> DeepgramMessage {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let wire = try? decoder.decode(Wire.self, from: data) else { return .ignored }

        if wire.type == "Error" || wire.errMsg != nil {
            return .error(wire.description ?? wire.message ?? wire.errMsg ?? "unknown error")
        }
        guard wire.type == "Results" else { return .ignored }
        let text = wire.channel?.alternatives.first?.transcript ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .ignored }
        let start = wire.start ?? 0
        return .transcript(
            TranscriptEvent(text: text, isFinal: wire.isFinal ?? false, start: start, end: start + (wire.duration ?? 0)))
    }

    private struct Wire: Decodable {
        struct Channel: Decodable {
            struct Alternative: Decodable { let transcript: String? }
            let alternatives: [Alternative]
        }
        let type: String?
        let isFinal: Bool?
        let start: Double?
        let duration: Double?
        let channel: Channel?
        let description: String?
        let message: String?
        let errMsg: String?
    }
}
