import AVFAudio
import Foundation
import os

/// Re-runs a transcription engine over a meeting's saved audio and returns a fresh transcript on the meeting clock.
struct Retranscriber: Sendable {
    let makeEngine: @Sendable () -> any TranscriptionEngine
    /// Seconds of audio fed per chunk.
    var chunkSeconds: Double = 1

    /// Transcribes me.m4a and them.m4a (whichever exist). Engine time 0 is the start of each file, which is
    /// then shifted by the stream's start offset from `meta.json`, the same offsets playback uses.
    /// `progress` reports 0...1 across all files.
    func run(
        folder: URL, offsets: [String: TimeInterval], locale: Locale,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> [TranscriptSegment] {
        let kinds = MeetingFiles.availableAudio(in: folder)
        var files: [(kind: AudioStreamKind, file: AVAudioFile)] = []
        for kind in kinds {
            files.append((kind, try AVAudioFile(forReading: MeetingFiles.audioURL(for: kind, in: folder))))
        }
        let totalFrames = max(1, files.reduce(Int64(0)) { $0 + $1.file.length })
        var doneFrames: Int64 = 0
        var segments: [TranscriptSegment] = []
        progress(0)
        for (kind, file) in files {
            let offset = offsets[kind.rawValue] ?? 0
            let speaker: TranscriptSpeaker = kind == .me ? .me : .them
            let base = doneFrames
            let events = try await transcribe(file: file, locale: locale) { frames in
                progress(Double(base + frames) / Double(totalFrames))
            }
            for event in events where event.isFinal {
                let text = event.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                let shifted = event.shifted(by: offset)
                segments.append(
                    TranscriptSegment(
                        id: UUID(), speaker: speaker, text: text, start: shifted.start, end: shifted.end, isFinal: true))
            }
            doneFrames += file.length
        }
        progress(1)
        return segments.enumerated()
            .sorted { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) }
            .map(\.element)
    }

    private func transcribe(
        file: AVAudioFile, locale: Locale, frames: @escaping @Sendable (Int64) -> Void
    ) async throws -> [TranscriptEvent] {
        let engine = makeEngine()
        let stream = try await engine.start(locale: locale)
        let collector = Task { () -> [TranscriptEvent] in
            var collected: [TranscriptEvent] = []
            for await event in stream { collected.append(event) }
            return collected
        }
        let format = file.processingFormat
        let chunkFrames = AVAudioFrameCount(max(1, chunkSeconds * format.sampleRate))
        var position: Int64 = 0
        do {
            while position < file.length {
                try Task.checkCancellation()
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames) else { break }
                try file.read(into: buffer, frameCount: chunkFrames)
                if buffer.frameLength == 0 { break }
                let hostTime = AVAudioTime.hostTime(forSeconds: Double(position) / format.sampleRate)
                await engine.feed(AudioChunk(buffer: buffer, hostTime: hostTime))
                position += Int64(buffer.frameLength)
                frames(position)
            }
        } catch {
            await engine.finish()
            collector.cancel()
            throw error
        }
        await engine.finish()
        return await collector.value
    }
}
