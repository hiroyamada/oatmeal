import Foundation
import Observation

/// Debug options, persisted in UserDefaults (not secrets).
@MainActor
@Observable
final class DebugSettings {
    static let writeWAVKey = "debug.writeWAV"

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// When true, each captured stream is also written to a WAV file in a temp folder.
    var writeWAV: Bool {
        get {
            access(keyPath: \.writeWAV)
            return defaults.bool(forKey: Self.writeWAVKey)
        }
        set {
            withMutation(keyPath: \.writeWAV) {
                defaults.set(newValue, forKey: Self.writeWAVKey)
            }
        }
    }
}
