import Foundation

/// Appends finalized segments to `transcript.jsonl`, one JSON object per line, one write per line.
actor TranscriptLog {
    private let handle: FileHandle
    private let encoder: JSONEncoder
    private var isClosed = false

    init(url: URL) throws {
        if !FileManager.default.fileExists(atPath: url.path) {
            guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
        handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    }

    func append(_ segment: TranscriptSegment) throws {
        guard !isClosed else { return }
        var line = try encoder.encode(StoredSegment(segment))
        line.append(0x0A)
        try handle.write(contentsOf: line)
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        try? handle.synchronize()
        try? handle.close()
    }

    /// Reads every complete line. Lines that fail to decode (e.g. a final line cut off by a crash) are skipped.
    /// Segments are returned ordered by start time; ties keep file order.
    static func read(from url: URL) -> [TranscriptSegment] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        var segments: [TranscriptSegment] = []
        for line in data.split(separator: 0x0A) where !line.isEmpty {
            if let stored = try? decoder.decode(StoredSegment.self, from: Data(line)) {
                segments.append(stored.segment)
            }
        }
        return segments.enumerated()
            .sorted { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) }
            .map(\.element)
    }

    /// Replaces the whole file with `segments`: written to a temp file, then swapped in atomically.
    static func rewrite(_ segments: [TranscriptSegment], to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var data = Data()
        for segment in segments {
            data.append(try encoder.encode(StoredSegment(segment)))
            data.append(0x0A)
        }
        try data.write(to: url, options: .atomic)
    }
}
