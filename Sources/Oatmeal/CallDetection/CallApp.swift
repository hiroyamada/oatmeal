import Foundation

/// An app (or family of browsers) that is commonly used for calls.
struct CallApp: Equatable, Hashable, Sendable {
    /// The catalog bundle ID; also the debounce key, so helper processes count as the app itself.
    let id: String
    let name: String
    let isBrowser: Bool

    /// Popup title, e.g. "Meeting detected in Zoom".
    var popupTitle: String {
        isBrowser ? "Possible call in \(name)" : "Meeting detected in \(name)"
    }
}

/// Known call apps by bundle ID.
enum CallAppCatalog {
    static let apps: [CallApp] = [
        CallApp(id: "us.zoom.xos", name: "Zoom", isBrowser: false),
        CallApp(id: "com.microsoft.teams2", name: "Microsoft Teams", isBrowser: false),
        CallApp(id: "com.microsoft.teams", name: "Microsoft Teams", isBrowser: false),
        CallApp(id: "com.apple.FaceTime", name: "FaceTime", isBrowser: false),
        CallApp(id: "com.tinyspeck.slackmacgap", name: "Slack", isBrowser: false),
        CallApp(id: "com.hnc.Discord", name: "Discord", isBrowser: false),
        CallApp(id: "com.cisco.webexmeetingsapp", name: "Webex", isBrowser: false),
        CallApp(id: "com.google.Chrome", name: "Chrome", isBrowser: true),
        CallApp(id: "com.apple.Safari", name: "Safari", isBrowser: true),
        CallApp(id: "company.thebrowser.Browser", name: "Arc", isBrowser: true),
        CallApp(id: "org.mozilla.firefox", name: "Firefox", isBrowser: true),
        CallApp(id: "com.microsoft.edgemac", name: "Edge", isBrowser: true),
        CallApp(id: "com.brave.Browser", name: "Brave", isBrowser: true),
    ]

    /// UserDefaults key (array of bundle IDs) for extra apps treated as call apps. DEBUG builds only.
    static let extraBundleIDsKey = "callDetection.extraBundleIDs"

    /// The call app a bundle ID belongs to. Helper processes (`com.google.Chrome.helper...`) map to
    /// their parent app. `extraApps` are checked after the built-in catalog. Returns nil for unknown
    /// apps and for `ownBundleID` (and its helpers).
    static func app(forBundleID bundleID: String, excluding ownBundleID: String? = nil, extraApps: [CallApp] = []) -> CallApp? {
        if let ownBundleID, belongs(bundleID, to: ownBundleID) { return nil }
        return (apps + extraApps).first { belongs(bundleID, to: $0.id) }
    }

    /// Extra call apps for testing, from `defaults write <bundle id> callDetection.extraBundleIDs -array ...`.
    /// Always empty in release builds.
    static func configuredExtraApps(defaults: UserDefaults = .standard) -> [CallApp] {
        #if DEBUG
        let ids = defaults.stringArray(forKey: extraBundleIDsKey) ?? []
        return ids.map { CallApp(id: $0, name: $0, isBrowser: false) }
        #else
        return []
        #endif
    }

    private static func belongs(_ bundleID: String, to parent: String) -> Bool {
        bundleID == parent || bundleID.hasPrefix(parent + ".")
    }
}
