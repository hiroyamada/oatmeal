import Foundation

/// Pure transition + debounce logic for call detection. Feed it one snapshot per poll.
struct CallDetector {
    /// Do not announce the same app again within this long.
    static let defaultDebounce: TimeInterval = 10 * 60

    private let ownBundleID: String?
    private let debounce: TimeInterval
    private var wasUsing: Set<CallApp> = []
    /// Extra apps to treat as call apps (testing hook); may change between polls.
    var extraApps: [CallApp] = []
    /// Call apps that were using the microphone at the last update.
    var appsUsingMic: Set<CallApp> { wasUsing }
    private var lastAnnounced: [CallApp: Date] = [:]

    init(ownBundleID: String? = nil, debounce: TimeInterval = CallDetector.defaultDebounce) {
        self.ownBundleID = ownBundleID
        self.debounce = debounce
    }

    /// Returns the known call apps that just started using the mic and should be offered to the user.
    /// While `isRecording`, transitions are tracked but nothing is announced (and nothing is debounced).
    mutating func update(processes: [AudioProcessSnapshot], now: Date, isRecording: Bool) -> [CallApp] {
        let using = Set(processes.compactMap { CallAppCatalog.app(forBundleID: $0.bundleID, excluding: ownBundleID, extraApps: extraApps) })
        defer { wasUsing = using }
        guard !isRecording else { return [] }
        var announced: [CallApp] = []
        for app in using.subtracting(wasUsing).sorted(by: { $0.id < $1.id }) {
            if let last = lastAnnounced[app], now.timeIntervalSince(last) < debounce { continue }
            lastAnnounced[app] = now
            announced.append(app)
        }
        return announced
    }
}
