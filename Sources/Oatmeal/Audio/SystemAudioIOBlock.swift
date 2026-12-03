import AudioToolbox
import CoreAudio

/// Builds the IOProc block for the process tap.
///
/// Declared in a nonisolated enum on purpose: a closure created inside an actor method would be
/// actor-isolated, and Swift 6 would then assert when Core Audio calls it on its real-time thread.
///
/// REAL-TIME RULES: the block must not allocate, lock, log, or use Swift concurrency. It only
/// reads the input list, down-mixes to mono into the SPSC ring buffer, and stores the host time.
enum SystemAudioIOBlock {
    static func make(ring: AudioRingBuffer, hostTime: AtomicHostTime) -> AudioDeviceIOBlock {
        return { _, inInputData, inInputTime, _, _ in
            hostTime.store(inInputTime.pointee.mHostTime)

            let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
            let bufferCount = list.count
            guard bufferCount > 0 else { return }

            let sampleSize = MemoryLayout<Float>.size
            let firstChannels = Int(max(list[0].mNumberChannels, 1))
            let frames = Int(list[0].mDataByteSize) / (sampleSize * firstChannels)
            var totalChannels = 0
            for index in 0..<bufferCount {
                totalChannels += Int(list[index].mNumberChannels)
            }
            guard frames > 0, totalChannels > 0 else { return }
            let scale = 1 / Float(totalChannels)

            ring.write(count: frames) { frame in
                var sum: Float = 0
                for index in 0..<bufferCount {
                    let buffer = list[index]
                    let channels = Int(buffer.mNumberChannels)
                    guard let data = buffer.mData,
                        Int(buffer.mDataByteSize) >= (frame + 1) * channels * sampleSize
                    else { continue }
                    let samples = data.assumingMemoryBound(to: Float.self)
                    for channel in 0..<channels {
                        sum += samples[frame * channels + channel]
                    }
                }
                return sum * scale
            }
        }
    }
}
