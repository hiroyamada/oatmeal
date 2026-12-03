import AVFoundation
import CoreMedia
import Foundation
import os

/// Writes one stream to an AAC mono .m4a file. Owned by `Recorder`; not thread-safe.
///
/// `@unchecked Sendable`: only the owning `Recorder` actor touches it, and it feeds one stream's chunks
/// strictly in order (a single consumer task per stream), so calls never overlap.
///
/// Presentation timestamps come from the number of frames already written, so the file is gap-free and
/// contiguous from its first sample; `startOffset` says where that first sample sits on the meeting clock.
final class RecordingStream: @unchecked Sendable {
    static let sampleRate: Double = 48_000
    static let bitRate = 48_000

    /// Seconds since the meeting start of this stream's first chunk.
    let startOffset: TimeInterval
    /// Frames on the file timeline so far, including dropped ones (they become gaps).
    private(set) var framesWritten: Int64 = 0
    private(set) var failed = false

    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let converter: AudioFormatConverter
    private let logger = Logger(category: "Audio")
    private var droppedBuffers = 0

    static var monoFormat: AVAudioFormat? {
        AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)
    }

    init(url: URL, startOffset: TimeInterval) throws {
        guard let format = Self.monoFormat else { throw CocoaError(.fileWriteUnknown) }
        self.startOffset = startOffset
        converter = AudioFormatConverter(outputFormat: format)
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .m4a)
        input = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: Self.sampleRate,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: Self.bitRate,
            ])
        input.expectsMediaDataInRealTime = true
        guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
    }

    /// Converts to mono 48 kHz and appends. Drops the buffer if the writer cannot keep up or has failed.
    func append(_ chunk: AudioChunk) async {
        guard !failed else { return }
        do {
            guard let buffer = try converter.convert(chunk), buffer.frameLength > 0 else { return }
            var attempts = 0
            while !input.isReadyForMoreMediaData && attempts < 40 {
                attempts += 1
                try? await Task.sleep(for: .milliseconds(5))
            }
            // A dropped buffer still advances the timeline, so later audio keeps its meeting-clock
            // position (a short gap) instead of shifting earlier and drifting from the transcript.
            guard input.isReadyForMoreMediaData else {
                droppedBuffers += 1
                if droppedBuffers == 1 { logger.error("Recorder is not keeping up; dropping audio") }
                framesWritten += Int64(buffer.frameLength)
                return
            }
            guard let sample = Self.makeSampleBuffer(buffer, framesBefore: framesWritten) else {
                logger.error("Could not build sample buffer")
                framesWritten += Int64(buffer.frameLength)
                return
            }
            if input.append(sample) {
                framesWritten += Int64(buffer.frameLength)
            } else {
                failed = true
                logger.error("Recording failed: \(self.writer.error?.localizedDescription ?? "unknown error")")
            }
        } catch {
            logger.error("Recorder conversion failed: \(error.localizedDescription)")
        }
    }

    /// Finishes the file; `completion` runs once it is fully written.
    func finish(completion: @escaping @Sendable () -> Void) {
        guard writer.status == .writing else {
            completion()
            return
        }
        input.markAsFinished()
        writer.finishWriting(completionHandler: completion)
    }

    private static func makeSampleBuffer(_ buffer: AVAudioPCMBuffer, framesBefore: Int64) -> CMSampleBuffer? {
        let scale = Int32(sampleRate)
        var description = buffer.format.streamDescription.pointee
        var formatDescription: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, asbd: &description, layoutSize: 0, layout: nil, magicCookieSize: 0,
            magicCookie: nil, extensions: nil, formatDescriptionOut: &formatDescription) == noErr,
            let formatDescription
        else { return nil }
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: scale),
            presentationTimeStamp: CMTime(value: framesBefore, timescale: scale), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreate(
            allocator: kCFAllocatorDefault, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil,
            refcon: nil, formatDescription: formatDescription, sampleCount: CMItemCount(buffer.frameLength),
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil,
            sampleBufferOut: &sample) == noErr, let sample
        else { return nil }
        guard CMSampleBufferSetDataBufferFromAudioBufferList(
            sample, blockBufferAllocator: kCFAllocatorDefault, blockBufferMemoryAllocator: kCFAllocatorDefault,
            flags: 0, bufferList: buffer.audioBufferList) == noErr
        else { return nil }
        return sample
    }
}
