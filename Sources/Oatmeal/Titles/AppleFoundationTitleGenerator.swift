import Foundation
import FoundationModels
import os

/// Names meetings with Apple's on-device language model. Nothing leaves the Mac.
actor AppleFoundationTitleGenerator: MeetingTitleGenerating {
    private let logger = Logger(category: "Titles")

    var availability: TitleModelAvailability {
        switch SystemLanguageModel.default.availability {
        case .available: return .available
        case let .unavailable(reason):
            switch reason {
            case .deviceNotEligible: return .deviceNotEligible
            case .appleIntelligenceNotEnabled: return .appleIntelligenceNotEnabled
            case .modelNotReady: return .modelNotReady
            @unknown default: return .unavailable
            }
        @unknown default: return .unavailable
        }
    }

    func title(for input: MeetingTitleInput) async throws -> String {
        let state = availability
        guard state == .available else { throw MeetingTitleError.unavailable(state) }
        if let identifier = input.localeIdentifier,
            !SystemLanguageModel.default.supportsLocale(Locale(identifier: identifier))
        {
            throw MeetingTitleError.unsupportedLocale
        }
        do {
            return try await respond(to: MeetingTitlePrompt.prompt(for: input))
        } catch LanguageModelSession.GenerationError.exceededContextWindowSize {
            // Non-Latin scripts use many more tokens per character; retry with a smaller excerpt.
            logger.info("Title prompt exceeded the context window; retrying with a smaller excerpt")
            return try await respond(to: MeetingTitlePrompt.prompt(for: input, budget: MeetingTitlePrompt.totalBudget / 3))
        }
    }

    private func respond(to prompt: String) async throws -> String {
        let session = LanguageModelSession(instructions: MeetingTitlePrompt.instructions)
        return try await session.respond(to: prompt).content
    }
}
