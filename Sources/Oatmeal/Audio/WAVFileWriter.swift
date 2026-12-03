import AVFAudio
import Foundation
import os

/// Writes chunks to a WAV file in the format of the first chunk (no conversion).
actor WAVFileWriter {
    private let url: URL
    private let logger = Logger(category: "Audio")
    private var file: AVAudioFile?
    private var failed = false

    init(url: URL) {
        self.url = url
    }

    /// Creates `<temporary>/<AppInfo.name>-debug/<yyyyMMdd-HHmmss>/` and returns it.
    static func makeDebugFolder(now: Date = Date()) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(AppInfo.name)-debug", isDirectory: true)
            .appendingPathComponent(formatter.string(from: now), isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    func write(_ chunk: AudioChunk) {
        guard !failed else { return }
        do {
            if file == nil {
                let format = chunk.buffer.format
                file = try AVAudioFile(
                    forWriting: url, settings: format.settings,
                    commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            }
            try file?.write(from: chunk.buffer)
        } catch {
            failed = true
            logger.error("WAV write failed: \(error.localizedDescription)")
        }
    }

    /// Finalizes the file. AVAudioFile writes its header when it is deallocated.
    func close() {
        file = nil
    }
}
