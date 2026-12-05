import Foundation

@testable import Oatmeal

/// Returns canned replies; never touches the real model.
actor FakeMeetingTitleGenerator: MeetingTitleGenerating {
    private var state: TitleModelAvailability
    private var reply: Result<String, any Error>
    private(set) var inputs: [MeetingTitleInput] = []
    private var beforeReply: (@Sendable () async -> Void)?

    init(availability: TitleModelAvailability = .available, reply: Result<String, any Error> = .success("Budget Review")) {
        state = availability
        self.reply = reply
    }

    var availability: TitleModelAvailability { state }

    /// Runs while a title is being "generated", e.g. to simulate the user renaming the meeting.
    func setBeforeReply(_ action: @escaping @Sendable () async -> Void) { beforeReply = action }

    func title(for input: MeetingTitleInput) async throws -> String {
        inputs.append(input)
        await beforeReply?()
        return try reply.get()
    }
}
