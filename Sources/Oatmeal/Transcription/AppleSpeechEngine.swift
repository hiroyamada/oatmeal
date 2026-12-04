import AVFAudio
import Foundation
import Speech
import os

/// On-device transcription with `SpeechAnalyzer` + `SpeechTranscriber` (volatile results, audio time ranges).
actor AppleSpeechEngine: TranscriptionEngine {
    /// Name recorded in `meta.json`.
    nonisolated static let name = "AppleSpeech"

    private let logger = Logger(category: "Transcription")
    private var analyzer: SpeechAnalyzer?
    private var converter: AudioFormatConverter?
    private var inputs: AsyncStream<AnalyzerInput>.Continuation?
    private var events: AsyncStream<TranscriptEvent>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var loggedConversionError = false
    /// True once any audio reached the analyzer. Finalizing an analyzer that never got input can wait forever.
    private var fedAudio = false
    private static let finalizeTimeout: Duration = .seconds(15)

    func start(locale: Locale) async throws -> AsyncStream<TranscriptEvent> {
        guard SpeechTranscriber.isAvailable else { throw TranscriptionError.unavailable }
        let transcriber = SpeechTranscriber.oatmeal(locale: locale)

        // Normally a no-op: the model manager has already installed the assets.
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw TranscriptionError.noCompatibleAudioFormat
        }
        converter = AudioFormatConverter(outputFormat: format)

        let (eventStream, eventContinuation) = AsyncStream.makeStream(of: TranscriptEvent.self)
        events = eventContinuation
        let log = logger
        resultsTask = Task {
            do {
                for try await result in transcriber.results {
                    let event = TranscriptEvent(
                        text: String(result.text.characters), isFinal: result.isFinal,
                        start: result.range.start.seconds, end: result.range.end.seconds)
                    eventContinuation.yield(event)
                }
            } catch {
                log.error("Transcriber results failed: \(error.localizedDescription)")
            }
            eventContinuation.finish()
        }

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (inputStream, inputContinuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
        self.analyzer = analyzer
        inputs = inputContinuation
        do {
            try await analyzer.start(inputSequence: inputStream)
        } catch {
            await teardown(cancel: true)
            throw error
        }
        return eventStream
    }

    func feed(_ chunk: AudioChunk) async {
        guard let converter, let inputs else { return }
        do {
            if let buffer = try converter.convert(chunk) {
                // No explicit start time: buffers are contiguous on the stream timeline (0 = first chunk).
                inputs.yield(AnalyzerInput(buffer: buffer))
                fedAudio = true
            }
        } catch {
            if !loggedConversionError {
                loggedConversionError = true
                logger.error("Dropping audio: \(error.localizedDescription)")
            }
        }
    }

    func finish() async {
        inputs?.finish()
        inputs = nil
        guard let analyzer else {
            await teardown(cancel: false)
            return
        }
        guard fedAudio else {
            // Nothing to finalize (e.g. no app played sound during the meeting).
            logger.info("Finishing transcriber that received no audio")
            await teardown(cancel: true)
            return
        }
        let log = logger
        let finalized = await AsyncTimeout.run(Self.finalizeTimeout) {
            do {
                try await analyzer.finalizeAndFinishThroughEndOfInput()
            } catch {
                log.error("Finalize failed: \(error.localizedDescription)")
            }
        }
        if !finalized { logger.error("Finalize timed out; cancelling the analyzer") }
        await teardown(cancel: !finalized)
    }

    private func teardown(cancel: Bool) async {
        inputs?.finish()
        inputs = nil
        if cancel {
            await analyzer?.cancelAndFinishNow()
            resultsTask?.cancel()
        }
        await resultsTask?.value
        events?.finish()
        events = nil
        resultsTask = nil
        analyzer = nil
        converter = nil
    }
}
