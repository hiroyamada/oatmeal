import Foundation
import Observation
import os

/// Decides when to title a meeting and applies the result. Kept apart from `AppState` so the rules are
/// testable with a fake generator. Never logs titles or transcript text.
@MainActor
@Observable
final class MeetingTitler {
    /// Last known state of the model, for the button tooltip and the settings line.
    private(set) var availability: TitleModelAvailability = .unavailable
    /// Meetings a title is being generated for.
    private(set) var running: Set<String> = []

    @ObservationIgnored private let generator: any MeetingTitleGenerating
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    @ObservationIgnored private let currentTitle: @MainActor (String) -> String?
    @ObservationIgnored private let setTitle: @MainActor (String, String) -> Void
    @ObservationIgnored private let logger = Logger(category: "Titles")

    init(
        generator: any MeetingTitleGenerating,
        isEnabled: @escaping @MainActor () -> Bool,
        currentTitle: @escaping @MainActor (String) -> String?,
        setTitle: @escaping @MainActor (String, String) -> Void
    ) {
        self.generator = generator
        self.isEnabled = isEnabled
        self.currentTitle = currentTitle
        self.setTitle = setTitle
    }

    func refreshAvailability() async {
        availability = await generator.availability
    }

    /// After Stop: titles the meeting if the setting is on, it still has the default title and it has
    /// enough content. The result is applied only if the title is still the default (the user may have renamed it).
    func autoTitle(meetingID: String, input: MeetingTitleInput) async {
        guard isEnabled(), input.hasContent, hasDefaultTitle(meetingID) else { return }
        guard input.hasEnoughForAutoTitle else {
            logger.info("Skipping automatic title: too little text")
            return
        }
        guard let title = await generate(meetingID: meetingID, input: input) else { return }
        guard hasDefaultTitle(meetingID) else { return }
        setTitle(meetingID, title)
    }

    /// The "Suggest title" button: replaces the title whatever it is now. Returns whether it changed.
    @discardableResult
    func suggestTitle(meetingID: String, input: MeetingTitleInput) async -> Bool {
        guard input.hasContent, let title = await generate(meetingID: meetingID, input: input) else { return false }
        setTitle(meetingID, title)
        return true
    }

    private func hasDefaultTitle(_ meetingID: String) -> Bool {
        currentTitle(meetingID)?.trimmingCharacters(in: .whitespacesAndNewlines) == MeetingFolderName.defaultTitle
    }

    private func generate(meetingID: String, input: MeetingTitleInput) async -> String? {
        running.insert(meetingID)
        defer { running.remove(meetingID) }
        await refreshAvailability()
        guard availability == .available else {
            logger.info("Title model unavailable: \(String(describing: self.availability), privacy: .public)")
            return nil
        }
        do {
            let raw = try await generator.title(for: input)
            guard let title = MeetingTitleSanitizer.sanitize(raw) else {
                logger.info("Title model returned no usable title")
                return nil
            }
            return title
        } catch {
            logger.info("Could not generate a title: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
