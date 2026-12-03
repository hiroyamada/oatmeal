import AVFAudio
import Foundation
import Observation
import os

/// Owns the mic and system capture sources, publishes smoothed levels for the UI, optionally
/// dumps each stream to a WAV file, and feeds each stream to its transcriber.
@MainActor
@Observable
final class CaptureController {
    private(set) var meLevel: Float = LevelMeter.floorDB
    private(set) var themLevel: Float = LevelMeter.floorDB
    private(set) var isCapturing = false
    private(set) var lastError: String?
    private(set) var debugRecordingFolder: URL?
    /// Start offsets of the recorded audio files (keys "me"/"them"); set when capture stops.
    private(set) var recordedOffsets: [String: TimeInterval] = [:]

    @ObservationIgnored private let mic: any AudioCaptureSource
    @ObservationIgnored private let system: any AudioCaptureSource
    @ObservationIgnored private let debugSettings: DebugSettings
    @ObservationIgnored private let requestMicPermission: @Sendable () async -> Bool
    @ObservationIgnored private let transcription: TranscriptionSession?
    @ObservationIgnored private let logger = Logger(category: "Audio")
    @ObservationIgnored private var consumers: [Task<Void, Never>] = []
    @ObservationIgnored private var writers: [WAVFileWriter] = []
    @ObservationIgnored private var recorder: Recorder?
    @ObservationIgnored private var activeSources: [any AudioCaptureSource] = []

    init(
        mic: any AudioCaptureSource,
        system: any AudioCaptureSource,
        debugSettings: DebugSettings,
        requestMicPermission: @escaping @Sendable () async -> Bool,
        transcription: TranscriptionSession? = nil
    ) {
        self.mic = mic
        self.system = system
        self.debugSettings = debugSettings
        self.requestMicPermission = requestMicPermission
        self.transcription = transcription
    }

    /// Uses the real capture sources and the system microphone permission prompt.
    convenience init(debugSettings: DebugSettings, transcription: TranscriptionSession?) {
        self.init(
            mic: MicCapture(), system: SystemAudioCapture(), debugSettings: debugSettings,
            requestMicPermission: { await AVAudioApplication.requestRecordPermission() },
            transcription: transcription)
    }

    /// Starts both sources. If one fails, the other keeps running and `lastError` explains.
    /// With a `recordingFolder`, each stream is also recorded to me.m4a / them.m4a there; without one,
    /// audio goes only to the transcribers.
    func start(recordingFolder: URL? = nil) async {
        guard !isCapturing else { return }
        lastError = nil
        recordedOffsets = [:]
        var errors: [String] = []

        // Starts the meeting clock; may first download the speech model (progress is shown in the UI).
        if let transcription { errors += await transcription.start() }

        if let recordingFolder {
            let clock = transcription?.clock ?? MeetingClock(startHostTime: mach_absolute_time())
            recorder = Recorder(folder: recordingFolder, clock: clock)
        }

        var writerFor: [AudioStreamKind: WAVFileWriter] = [:]
        if debugSettings.writeWAV {
            do {
                let folder = try WAVFileWriter.makeDebugFolder()
                debugRecordingFolder = folder
                logger.info("Writing debug WAVs to \(folder.path, privacy: .public)")
                writerFor[.me] = WAVFileWriter(url: folder.appendingPathComponent("me.wav"))
                writerFor[.them] = WAVFileWriter(url: folder.appendingPathComponent("them.wav"))
            } catch {
                logger.error("Cannot create debug folder: \(error.localizedDescription)")
                errors.append("Debug recording unavailable: \(error.localizedDescription)")
            }
        }
        writers = Array(writerFor.values)

        if await requestMicPermission() {
            if let message = await startSource(mic, kind: .me, writer: writerFor[.me]) { errors.append(message) }
        } else {
            logger.error("Microphone permission denied")
            errors.append("Microphone access was denied. Enable it in System Settings > Privacy & Security > Microphone.")
        }
        if let message = await startSource(system, kind: .them, writer: writerFor[.them]) { errors.append(message) }

        isCapturing = !consumers.isEmpty
        if !errors.isEmpty { lastError = errors.joined(separator: "\n") }
        if !isCapturing {
            await finishWriters()
            await transcription?.finish()
        }
    }

    /// Stops everything and finalizes any WAV files.
    func stop() async {
        for source in activeSources { await source.stop() }
        activeSources = []
        // Sources finish their streams on stop; wait so every chunk is handled and written.
        for task in consumers { await task.value }
        consumers = []
        await finishWriters()
        await transcription?.finish()
        isCapturing = false
        meLevel = LevelMeter.floorDB
        themLevel = LevelMeter.floorDB
    }

    // MARK: - Private

    /// Returns an error message on failure.
    private func startSource(_ source: any AudioCaptureSource, kind: AudioStreamKind, writer: WAVFileWriter?) async -> String? {
        do {
            let stream = try await source.start()
            activeSources.append(source)
            let recorder = recorder
            consumers.append(
                Task { [weak self] in
                    for await chunk in stream {
                        self?.handle(chunk, kind: kind)
                        await writer?.write(chunk)
                        await recorder?.append(chunk, kind: kind)
                        await self?.transcription?.feed(chunk, kind: kind)
                    }
                })
            return nil
        } catch {
            logger.error("Failed to start \(kind.rawValue, privacy: .public) capture: \(error.localizedDescription)")
            let name = kind == .me ? "Microphone" : "System audio"
            return "\(name) capture failed: \(error.localizedDescription)"
        }
    }

    private func handle(_ chunk: AudioChunk, kind: AudioStreamKind) {
        let measured = LevelMeter.measure(chunk.buffer).rmsDB
        switch kind {
        case .me: meLevel = LevelMeter.smooth(previous: meLevel, measured: measured)
        case .them: themLevel = LevelMeter.smooth(previous: themLevel, measured: measured)
        }
    }

    private func finishWriters() async {
        for writer in writers { await writer.close() }
        writers = []
        if let recorder {
            recordedOffsets = await recorder.finish()
            self.recorder = nil
        }
    }

    /// Best effort on app quit: finalizes the m4a files, waiting briefly. Blocks the main thread.
    func finishRecordingForTermination(timeout: TimeInterval = 3) {
        guard let recorder else { return }
        let semaphore = DispatchSemaphore(value: 0)
        Task.detached {
            await recorder.finish()
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + timeout)
    }
}
