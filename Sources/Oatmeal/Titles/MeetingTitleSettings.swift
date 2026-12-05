import Foundation
import Observation

/// Whether finished meetings still named "Meeting" are titled automatically. Default on.
@MainActor
@Observable
final class MeetingTitleSettings {
    static let enabledKey = "autoTitle.enabled"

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
}
