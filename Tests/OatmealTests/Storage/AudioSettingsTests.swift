import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct AudioSettingsTests {
    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
    }

    @Test func defaultsToForeverAndNotOnboarded() throws {
        let settings = AudioSettings(defaults: try makeDefaults())
        #expect(settings.retention == .forever)
        #expect(!settings.hasSeenOnboarding)
    }

    @Test func persists() throws {
        let defaults = try makeDefaults()
        let settings = AudioSettings(defaults: defaults)
        settings.retention = .thirtyDays
        settings.hasSeenOnboarding = true
        let reloaded = AudioSettings(defaults: defaults)
        #expect(reloaded.retention == .thirtyDays)
        #expect(reloaded.hasSeenOnboarding)
    }

    @Test func unknownStoredValueFallsBackToForever() throws {
        let defaults = try makeDefaults()
        defaults.set("bogus", forKey: AudioSettings.retentionKey)
        #expect(AudioSettings(defaults: defaults).retention == .forever)
    }
}
