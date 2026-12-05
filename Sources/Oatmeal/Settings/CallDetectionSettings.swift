import Foundation
import Observation

/// Whether to offer starting notes when another app starts using the microphone, and whether to stop
/// recording when that call ends. Both default on.
@MainActor
@Observable
final class CallDetectionSettings {
    static let enabledKey = "callDetection.enabled"
    static let stopWhenCallEndsKey = "callDetection.stopWhenCallEnds"

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isEnabled: Bool {
        get {
            access(keyPath: \.isEnabled)
            return defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        }
        set {
            withMutation(keyPath: \.isEnabled) { defaults.set(newValue, forKey: Self.enabledKey) }
        }
    }

    var stopWhenCallEnds: Bool {
        get {
            access(keyPath: \.stopWhenCallEnds)
            return defaults.object(forKey: Self.stopWhenCallEndsKey) as? Bool ?? true
        }
        set {
            withMutation(keyPath: \.stopWhenCallEnds) { defaults.set(newValue, forKey: Self.stopWhenCallEndsKey) }
        }
    }
}
