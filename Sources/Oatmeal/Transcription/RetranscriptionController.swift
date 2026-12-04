import Foundation
import Observation
import os

/// Runs "Re-transcribe" on a past meeting and swaps the new transcript in (rewriting transcript.jsonl atomically).
@MainActor
@Observable
final class RetranscriptionController {
    private(set) var state: RetranscriptionState = .idle
    /// Folder id of the meeting being re-transcribed.
    private(set) var activeMeetingID: String?

    @ObservationIgnored private let models: (any SpeechModelPreparing)?
    @ObservationIgnored private let resolveLocale: @MainActor () async -> Locale
    @ObservationIgnored private let retranscriber: Retranscriber
    @ObservationIgnored private let engineName: () -> String
    @ObservationIgnored private let logger = Logger(category: "Transcription")

    init(
        models: (any SpeechModelPreparing)?, resolveLocale: @escaping @MainActor () async -> Locale,
        engineName: @autoclosure @escaping () -> String, makeEngine: @escaping @Sendable () -> any TranscriptionEngine
    ) {
        self.models = models
        self.resolveLocale = resolveLocale
        self.engineName = engineName
        retranscriber = Retranscriber(makeEngine: makeEngine)
    }

    func run(on document: MeetingDocument) async {
        guard !state.isRunning else { return }
        activeMeetingID = document.id
        state = .running(fraction: 0)
        defer { activeMeetingID = nil }
        do {
            let locale = await resolveLocale()
            try await models?.prepare(locale: locale)
            let box = ProgressRelay { [weak self] value in self?.state = .running(fraction: value) }
            let segments = try await retranscriber.run(
                folder: document.folder, offsets: document.meta.streamOffsets, locale: locale
            ) { value in box.report(value) }
            try document.replaceTranscript(segments, engineName: engineName(), localeIdentifier: locale.identifier)
            state = .idle
        } catch {
            logger.error("Re-transcription failed: \(error.localizedDescription)")
            state = .failed(error.localizedDescription)
        }
    }

    func dismissError() {
        if case .failed = state { state = .idle }
    }
}

/// Hops progress reports from a background task onto the main actor.
private final class ProgressRelay: Sendable {
    private let apply: @MainActor @Sendable (Double) -> Void

    init(apply: @escaping @MainActor @Sendable (Double) -> Void) {
        self.apply = apply
    }

    func report(_ value: Double) {
        let apply = apply
        Task { @MainActor in apply(value) }
    }
}
