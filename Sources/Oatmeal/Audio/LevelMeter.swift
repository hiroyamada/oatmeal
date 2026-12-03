import AVFAudio
import Foundation

/// Computes RMS / peak levels in dBFS.
enum LevelMeter {
    /// Anything quieter than this is reported as this value.
    static let floorDB: Float = -80
    static let ceilingDB: Float = 0

    /// Measures all channels of a float32 buffer. Non-float buffers read as silence.
    static func measure(_ buffer: AVAudioPCMBuffer) -> AudioLevel {
        guard let channels = buffer.floatChannelData else { return .silence }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return .silence }
        let channelCount = Int(buffer.format.channelCount)
        var sumSquares: Double = 0
        var peak: Float = 0
        var total = 0
        if buffer.format.isInterleaved {
            let count = frames * channelCount
            accumulate(UnsafeBufferPointer(start: channels[0], count: count), sumSquares: &sumSquares, peak: &peak)
            total = count
        } else {
            for channel in 0..<channelCount {
                accumulate(UnsafeBufferPointer(start: channels[channel], count: frames), sumSquares: &sumSquares, peak: &peak)
                total += frames
            }
        }
        guard total > 0 else { return .silence }
        let rms = Float((sumSquares / Double(total)).squareRoot())
        return AudioLevel(rmsDB: decibels(fromLinear: rms), peakDB: decibels(fromLinear: peak))
    }

    /// Converts a linear amplitude (1.0 = full scale) to dBFS, clamped to `floorDB...ceilingDB`.
    static func decibels(fromLinear value: Float) -> Float {
        guard value > 0 else { return floorDB }
        let db = 20 * log10(value)
        return min(ceilingDB, max(floorDB, db))
    }

    /// Smooths a meter reading: rises instantly, falls by `decay` of the gap per update.
    static func smooth(previous: Float, measured: Float, decay: Float = 0.25) -> Float {
        if measured >= previous { return measured }
        return max(floorDB, previous + (measured - previous) * decay)
    }

    private static func accumulate(_ samples: UnsafeBufferPointer<Float>, sumSquares: inout Double, peak: inout Float) {
        for sample in samples {
            sumSquares += Double(sample) * Double(sample)
            peak = max(peak, abs(sample))
        }
    }
}
