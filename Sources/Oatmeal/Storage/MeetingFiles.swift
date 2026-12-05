import Foundation

/// File names inside a meeting folder.
enum MeetingFiles {
    static let transcript = "transcript.jsonl"
    static let scratch = "scratch.md"
    static let meta = "meta.json"
    static let meAudio = "me.m4a"
    static let themAudio = "them.m4a"
    /// The only audio files the app ever creates or deletes, by exact name.
    static let audioNames = [meAudio, themAudio]

    static func transcriptURL(in folder: URL) -> URL { folder.appendingPathComponent(transcript) }
    static func scratchURL(in folder: URL) -> URL { folder.appendingPathComponent(scratch) }
    static func metaURL(in folder: URL) -> URL { folder.appendingPathComponent(meta) }

    static func audioName(for kind: AudioStreamKind) -> String {
        switch kind {
        case .me: return meAudio
        case .them: return themAudio
        }
    }

    static func audioURL(for kind: AudioStreamKind, in folder: URL) -> URL {
        folder.appendingPathComponent(audioName(for: kind))
    }

    /// Streams whose audio file exists in the folder.
    static func availableAudio(in folder: URL) -> [AudioStreamKind] {
        [AudioStreamKind.me, .them].filter {
            FileManager.default.fileExists(atPath: audioURL(for: $0, in: folder).path)
        }
    }
}
