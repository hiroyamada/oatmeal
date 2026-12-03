/// Which side of the conversation a stream carries.
enum AudioStreamKind: String, Sendable {
    /// The local user's microphone.
    case me
    /// Everyone else, captured from system audio.
    case them
}
