import Foundation
import Observation
import Speech
import os

/// Downloads the on-device speech model for a locale and exposes progress for the UI.
@MainActor
@Observable
final class SpeechModelManager: SpeechModelPreparing {
    enum State: Equatable {
        case idle
        case checking
        /// Fraction completed, 0...1.
        case downloading(Double)
        case ready
        case failed(String)
    }

    private(set) var state: State = .idle

    @ObservationIgnored private let logger = Logger(category: "Transcription")

    /// Marks the model ready if it is already installed for `locale`, without downloading anything.
    /// Leaves a download in progress alone.
    func refreshInstalled(locale: Locale) async {
        switch state {
        case .checking, .downloading: return
        case .idle, .ready, .failed: break
        }
        guard SpeechTranscriber.isAvailable else { return }
        let transcriber = SpeechTranscriber.oatmeal(locale: locale)
        do {
            let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber])
            state = request == nil ? .ready : .idle
        } catch {
            logger.error("Could not check the speech model: \(error.localizedDescription)")
        }
    }

    func prepare(locale: Locale) async throws {
        state = .checking
        do {
            guard SpeechTranscriber.isAvailable else { throw TranscriptionError.unavailable }
            let transcriber = SpeechTranscriber.oatmeal(locale: locale)
            guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else {
                state = .ready
                return
            }
            logger.info("Downloading speech model")
            state = .downloading(0)
            let progress = request.progress
            let poller = Task { [weak self] in
                while !Task.isCancelled {
                    self?.state = .downloading(progress.fractionCompleted)
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
            defer { poller.cancel() }
            try await request.downloadAndInstall()
            state = .ready
        } catch {
            logger.error("Speech model preparation failed: \(error.localizedDescription)")
            state = .failed(error.localizedDescription)
            throw error
        }
    }
}
