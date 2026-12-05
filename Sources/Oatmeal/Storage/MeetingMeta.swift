import Foundation

/// Contents of `meta.json`.
struct MeetingMeta: Codable, Hashable, Sendable {
    var title: String
    var startedAt: Date
    var endedAt: Date?
    var localeIdentifier: String?
    /// Names of the transcription engines used, e.g. "AppleSpeech".
    var engines: [String]
    /// Per-stream start offset: seconds since the meeting start of the stream's first chunk. Keys: "me", "them".
    var streamOffsets: [String: TimeInterval]
    /// Attendee names from the matching calendar event, if any. Optional so older meta.json files still decode.
    var attendees: [String]? = nil

    static func read(from folder: URL) throws -> MeetingMeta {
        let data = try Data(contentsOf: MeetingFiles.metaURL(in: folder))
        return try decoder.decode(MeetingMeta.self, from: data)
    }

    func write(to folder: URL) throws {
        let data = try Self.encoder.encode(self)
        try data.write(to: MeetingFiles.metaURL(in: folder), options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
