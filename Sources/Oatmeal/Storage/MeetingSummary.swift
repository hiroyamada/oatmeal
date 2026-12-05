import Foundation

/// A meeting folder on disk plus its metadata, as shown in the sidebar.
struct MeetingSummary: Identifiable, Hashable, Sendable {
    let folder: URL
    var meta: MeetingMeta

    /// The folder name, which is unique within the root.
    var id: String { folder.lastPathComponent }
}
