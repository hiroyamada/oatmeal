/// Produces a short title for a meeting. Returns the model's raw reply; callers run it through
/// `MeetingTitleSanitizer`.
protocol MeetingTitleGenerating: Sendable {
    var availability: TitleModelAvailability { get async }
    func title(for input: MeetingTitleInput) async throws -> String
}

extension MeetingTitleGenerating {
    var isAvailable: Bool {
        get async { await availability == .available }
    }
}
