import Foundation
import Testing

@testable import Oatmeal

@MainActor
struct CaptureControllerTests {
    private func makeSettings() throws -> DebugSettings {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        return DebugSettings(defaults: defaults)
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<150 where !condition() {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    @Test func updatesLevelsFromBothSources() async throws {
        let mic = FakeAudioSource(amplitude: 1)
        let system = FakeAudioSource(amplitude: 0.5)
        let controller = CaptureController(
            mic: mic, system: system, debugSettings: try makeSettings(), requestMicPermission: { true })

        await controller.start()
        #expect(controller.isCapturing)
        try await waitUntil { controller.meLevel > -10 && controller.themLevel > -15 }
        #expect(controller.meLevel > -10)
        #expect(controller.themLevel > -15)
        #expect(controller.lastError == nil)

        await controller.stop()
        #expect(!controller.isCapturing)
        #expect(controller.meLevel == LevelMeter.floorDB)
        #expect(await mic.stopCount == 1)
        #expect(await system.stopCount == 1)
    }

    @Test func keepsMicRunningWhenSystemAudioFails() async throws {
        let controller = CaptureController(
            mic: FakeAudioSource(), system: FakeAudioSource(failOnStart: true),
            debugSettings: try makeSettings(), requestMicPermission: { true })

        await controller.start()
        #expect(controller.isCapturing)
        #expect(controller.lastError?.contains("System audio") == true)
        await controller.stop()
    }

    @Test func deniedMicPermissionStillStartsSystemAudio() async throws {
        let mic = FakeAudioSource()
        let controller = CaptureController(
            mic: mic, system: FakeAudioSource(), debugSettings: try makeSettings(), requestMicPermission: { false })

        await controller.start()
        #expect(controller.isCapturing)
        #expect(controller.lastError?.contains("Microphone") == true)
        #expect(await mic.startCount == 0)
        await controller.stop()
    }

    @Test func notCapturingWhenEverythingFails() async throws {
        let controller = CaptureController(
            mic: FakeAudioSource(failOnStart: true), system: FakeAudioSource(failOnStart: true),
            debugSettings: try makeSettings(), requestMicPermission: { true })

        await controller.start()
        #expect(!controller.isCapturing)
        #expect(controller.lastError != nil)
    }
}
