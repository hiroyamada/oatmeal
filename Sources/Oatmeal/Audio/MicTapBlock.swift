import AVFAudio

/// Builds the `installTap` block for the microphone.
///
/// Nonisolated on purpose (see `SystemAudioIOBlock`): the block runs on an audio thread and must
/// only copy the buffer and yield into the (Sendable) continuation.
enum MicTapBlock {
    static func make(continuation: AsyncStream<AudioChunk>.Continuation) -> AVAudioNodeTapBlock {
        return { buffer, when in
            // AVAudioEngine may reuse `buffer`, so copy before handing it off.
            guard let copy = buffer.makeCopy() else { return }
            continuation.yield(AudioChunk(buffer: copy, hostTime: when.hostTime))
        }
    }
}
