import AVFAudio
import Dispatch

/// Non-real-time consumer: periodically drains an `AudioRingBuffer` into freshly allocated
/// mono float32 `AVAudioPCMBuffer`s and yields them as `AudioChunk`s.
///
/// `@unchecked Sendable` justification: `timer` is only mutated by `start()`/`stop()`, which the
/// owning actor calls serially; `drain()` only runs on `queue` (a serial queue), which is the
/// single consumer of the ring buffer. `stop()` performs its last drain via `queue.sync`.
final class AudioRingDrainer: @unchecked Sendable {
    private let ring: AudioRingBuffer
    private let hostTime: AtomicHostTime
    private let continuation: AsyncStream<AudioChunk>.Continuation
    private let format: AVAudioFormat
    private let queue = DispatchQueue(label: "\(AppInfo.bundleID).audio.drain", qos: .utility)
    private var timer: DispatchSourceTimer?
    private let maxFramesPerChunk = 16_384

    init?(
        sampleRate: Double,
        ring: AudioRingBuffer,
        hostTime: AtomicHostTime,
        continuation: AsyncStream<AudioChunk>.Continuation
    ) {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)
        else { return nil }
        self.format = format
        self.ring = ring
        self.hostTime = hostTime
        self.continuation = continuation
    }

    func start(interval: DispatchTimeInterval = .milliseconds(15)) {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in
            self?.drain()
        }
        self.timer = timer
        timer.resume()
    }

    /// Stops the timer and flushes whatever is left in the ring buffer.
    func stop() {
        timer?.cancel()
        timer = nil
        queue.sync { drain() }
    }

    private func drain() {
        var remaining = ring.availableToRead
        while remaining > 0 {
            let wanted = min(remaining, maxFramesPerChunk)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(wanted)),
                let channels = buffer.floatChannelData
            else { return }
            let read = ring.read(into: channels[0], maxCount: wanted)
            guard read > 0 else { return }
            buffer.frameLength = AVAudioFrameCount(read)
            // Approximate: the latest IOProc input host time, not the exact start of this chunk.
            continuation.yield(AudioChunk(buffer: buffer, hostTime: hostTime.load()))
            remaining -= read
        }
    }
}
