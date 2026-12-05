import Foundation
import Observation

/// Audio retention and onboarding state, persisted in UserDefaults (not secrets).
@MainActor
@Observable
final class AudioSettings {
    static let retentionKey = "audio.retention"
    static let onboardingKey = "onboarding.hasSeen"

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var retention: AudioRetention {
        get {
            access(keyPath: \.retention)
            return defaults.string(forKey: Self.retentionKey).flatMap(AudioRetention.init(rawValue:)) ?? .default
        }
        set {
            withMutation(keyPath: \.retention) {
                defaults.set(newValue.rawValue, forKey: Self.retentionKey)
            }
        }
    }

    var hasSeenOnboarding: Bool {
        get {
            access(keyPath: \.hasSeenOnboarding)
            return defaults.bool(forKey: Self.onboardingKey)
        }
        set {
            withMutation(keyPath: \.hasSeenOnboarding) {
                defaults.set(newValue, forKey: Self.onboardingKey)
            }
        }
    }
}
