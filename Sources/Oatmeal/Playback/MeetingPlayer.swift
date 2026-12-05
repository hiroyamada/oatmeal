import AVFoundation
import Foundation
import Observation
import os

/// Plays both sides of a meeting in sync. All times exposed here are on the meeting clock
/// (seconds since the meeting started), so they line up with transcript segment times.
@MainActor
@Observable
final class MeetingPlayer {
    static let speeds: [Float] = [1, 1.5, 2]

    private(set) var isReady = false
    private(set) var loadError: String?
    private(set) var isPlaying = false
    /// Meeting-clock time of the playhead.
    private(set) var currentTime: TimeInterval = 0
    /// Meeting-clock time of the first sample (earliest stream start).
    private(set) var startTime: TimeInterval = 0
    /// Length of the combined audio in seconds.
    private(set) var duration: TimeInterval = 0
    private(set) var speed: Float = 1
    private(set) var mix = PlaybackMix()
    private(set) var availableStreams: [AudioStreamKind] = []

    var endTime: TimeInterval { startTime + duration }

    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let offsets: [String: TimeInterval]
    @ObservationIgnored private let logger = Logger(category: "Playback")
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var tracks: [AudioStreamKind: AVMutableCompositionTrack] = [:]
    @ObservationIgnored private var item: AVPlayerItem?
    @ObservationIgnored nonisolated(unsafe) private var timeObserver: Any?
    @ObservationIgnored nonisolated(unsafe) private var endObserver: (any NSObjectProtocol)?

    init(folder: URL, offsets: [String: TimeInterval]) {
        self.folder = folder
        self.offsets = offsets
    }

    deinit {
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    /// Builds the composition and the player. Safe to call once.
    func load() async {
        guard player == nil else { return }
        do {
            let built = try await MeetingComposition.build(folder: folder, offsets: offsets)
            guard !built.tracks.isEmpty else {
                loadError = "No audio files found."
                return
            }
            tracks = built.tracks
            availableStreams = [AudioStreamKind.me, .them].filter { built.tracks[$0] != nil }
            startTime = built.base
            duration = built.duration
            currentTime = built.base

            let item = AVPlayerItem(asset: built.composition)
            item.audioTimePitchAlgorithm = .spectral
            self.item = item
            let player = AVPlayer(playerItem: item)
            player.defaultRate = speed
            self.player = player
            applyMix()

            timeObserver = player.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main
            ) { [weak self] time in
                MainActor.assumeIsolated { self?.timeChanged(time) }
            }
            endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.isPlaying = false }
            }
            isReady = true
        } catch {
            logger.error("Could not load meeting audio: \(error.localizedDescription)")
            loadError = "Could not load audio: \(error.localizedDescription)"
        }
    }

    func play() {
        guard let player else { return }
        if currentTime >= endTime - 0.05 { seek(to: startTime) }
        player.play()  // uses defaultRate = speed
        isPlaying = true
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func togglePlayPause() {
        if isPlaying { pause() } else { play() }
    }

    /// Seeks to a meeting-clock time (clamped to the audio) without changing play state.
    func seek(to meetingTime: TimeInterval) {
        let clamped = min(max(meetingTime, startTime), endTime)
        currentTime = clamped
        player?.seek(
            to: CMTime(seconds: clamped - startTime, preferredTimescale: 600), toleranceBefore: .zero,
            toleranceAfter: .zero)
    }

    /// Seeks and starts playing (used when a transcript line is clicked).
    func seekAndPlay(to meetingTime: TimeInterval) {
        seek(to: meetingTime)
        play()
    }

    func setSpeed(_ newSpeed: Float) {
        speed = newSpeed
        player?.defaultRate = newSpeed
        if isPlaying { player?.rate = newSpeed }
    }

    func toggleMute(_ kind: AudioStreamKind) {
        if mix.muted.contains(kind) { mix.muted.remove(kind) } else { mix.muted.insert(kind) }
        applyMix()
    }

    func toggleSolo(_ kind: AudioStreamKind) {
        mix.solo = mix.solo == kind ? nil : kind
        applyMix()
    }

    // MARK: - Private

    private func timeChanged(_ time: CMTime) {
        guard time.isValid, time.isNumeric else { return }
        currentTime = min(max(startTime + time.seconds, startTime), endTime)
    }

    private func applyMix() {
        guard let item else { return }
        let audioMix = AVMutableAudioMix()
        audioMix.inputParameters = tracks.map { kind, track in
            let parameters = AVMutableAudioMixInputParameters(track: track)
            parameters.setVolume(mix.volume(for: kind), at: .zero)
            return parameters
        }
        item.audioMix = audioMix
    }
}
