import AVFAudio

/// A buffer of captured audio plus the host time it was captured at.
///
/// `@unchecked Sendable`: `AVAudioPCMBuffer` is not `Sendable`, but capture sources always hand
/// out a freshly allocated (or copied) buffer and never touch it again after yielding it, so
/// consumers are the sole users of it.
struct AudioChunk: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    /// Mach host time (`mach_absolute_time` units) of the start of the audio, as reported by Core Audio.
    let hostTime: UInt64
}
