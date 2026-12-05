import Foundation
import os

/// Deletes expired audio from meeting folders. Only ever removes `me.m4a` / `them.m4a`, by exact name,
/// directly inside a (non-symlink) meeting folder that sits directly under `root`. Text files are never touched.
struct RetentionSweeper: Sendable {
    static let thirtyDays: TimeInterval = 30 * 24 * 60 * 60

    let root: URL
    let now: @Sendable () -> Date

    init(root: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.root = root
        self.now = now
    }

    /// Returns the files that were deleted.
    @discardableResult
    func sweep(retention: AudioRetention) -> [URL] {
        guard retention == .thirtyDays else { return [] }
        let fileManager = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        guard let entries = try? fileManager.contentsOfDirectory(
            at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        else { return [] }
        let cutoff = now().addingTimeInterval(-Self.thirtyDays)
        let logger = Logger(category: "Storage")
        var deleted: [URL] = []
        for folder in entries {
            guard let values = try? folder.resourceValues(forKeys: Set(keys)),
                values.isDirectory == true, values.isSymbolicLink != true,
                let meta = try? MeetingMeta.read(from: folder), meta.startedAt < cutoff
            else { continue }
            for name in MeetingFiles.audioNames {
                let file = folder.appendingPathComponent(name)
                guard let attributes = try? fileManager.attributesOfItem(atPath: file.path),
                    attributes[.type] as? FileAttributeType == .typeRegular
                else { continue }
                do {
                    try fileManager.removeItem(at: file)
                    deleted.append(file)
                } catch {
                    logger.error("Could not delete expired audio: \(error.localizedDescription)")
                }
            }
        }
        if !deleted.isEmpty { logger.info("Retention sweep removed \(deleted.count) audio file(s)") }
        return deleted
    }
}
