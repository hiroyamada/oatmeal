import Foundation
import Testing

@testable import Oatmeal

struct CallDetectorTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func proc(_ bundleID: String, pid: Int32 = 1) -> AudioProcessSnapshot {
        AudioProcessSnapshot(bundleID: bundleID, pid: pid)
    }

    @Test func catalogMapsKnownAppsAndHelpers() {
        #expect(CallAppCatalog.app(forBundleID: "us.zoom.xos")?.name == "Zoom")
        #expect(CallAppCatalog.app(forBundleID: "com.google.Chrome.helper.Renderer")?.id == "com.google.Chrome")
        #expect(CallAppCatalog.app(forBundleID: "com.google.Chrome")?.isBrowser == true)
        #expect(CallAppCatalog.app(forBundleID: "com.google.ChromeX") == nil)
        #expect(CallAppCatalog.app(forBundleID: "com.example.Recorder") == nil)
        #expect(CallAppCatalog.app(forBundleID: "dev.oatmeal.Oatmeal", excluding: "dev.oatmeal.Oatmeal") == nil)
        #expect(CallAppCatalog.app(forBundleID: "dev.oatmeal.Oatmeal.helper", excluding: "dev.oatmeal.Oatmeal") == nil)
    }

    @Test func titlesNameTheApp() {
        #expect(CallAppCatalog.app(forBundleID: "us.zoom.xos")?.popupTitle == "Meeting detected in Zoom")
        #expect(CallAppCatalog.app(forBundleID: "com.google.Chrome")?.popupTitle == "Possible call in Chrome")
    }

    @Test func extraAppsAreMatchedAfterTheCatalog() {
        let extra = [CallApp(id: "com.apple.QuickTimePlayerX", name: "com.apple.QuickTimePlayerX", isBrowser: false)]
        #expect(CallAppCatalog.app(forBundleID: "com.apple.QuickTimePlayerX") == nil)
        #expect(CallAppCatalog.app(forBundleID: "com.apple.QuickTimePlayerX", extraApps: extra)?.id == "com.apple.QuickTimePlayerX")
        #expect(CallAppCatalog.app(forBundleID: "com.apple.QuickTimePlayerX.helper", extraApps: extra) != nil)
        #expect(CallAppCatalog.app(forBundleID: "us.zoom.xos", extraApps: extra)?.name == "Zoom")
        #expect(CallAppCatalog.app(forBundleID: "com.apple.QuickTimePlayerX", excluding: "com.apple.QuickTimePlayerX", extraApps: extra) == nil)
    }

    @Test func configuredExtraAppsReadDefaultsInDebugOnly() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        #expect(CallAppCatalog.configuredExtraApps(defaults: defaults).isEmpty)
        defaults.set(["com.example.A", "com.example.B"], forKey: CallAppCatalog.extraBundleIDsKey)
        #if DEBUG
        #expect(CallAppCatalog.configuredExtraApps(defaults: defaults).map(\.id) == ["com.example.A", "com.example.B"])
        #else
        #expect(CallAppCatalog.configuredExtraApps(defaults: defaults).isEmpty)
        #endif
    }

    @Test func detectorUsesExtraApps() {
        var detector = CallDetector()
        detector.extraApps = [CallApp(id: "com.example.Rec", name: "Rec", isBrowser: false)]
        #expect(detector.update(processes: [proc("com.example.Rec")], now: t0, isRecording: false).map(\.id) == ["com.example.Rec"])
        #expect(detector.appsUsingMic.map(\.id) == ["com.example.Rec"])
    }

    @Test func announcesOnTransitionOnly() {
        var detector = CallDetector()
        #expect(detector.update(processes: [], now: t0, isRecording: false).isEmpty)
        let started = detector.update(processes: [proc("us.zoom.xos")], now: t0, isRecording: false)
        #expect(started.map(\.name) == ["Zoom"])
        // Still using: no repeat.
        #expect(detector.update(processes: [proc("us.zoom.xos")], now: t0.addingTimeInterval(3), isRecording: false).isEmpty)
    }

    @Test func ignoresUnknownAndOwnApp() {
        var detector = CallDetector(ownBundleID: "dev.oatmeal.Oatmeal")
        let result = detector.update(
            processes: [proc("com.example.Recorder"), proc("dev.oatmeal.Oatmeal")], now: t0, isRecording: false)
        #expect(result.isEmpty)
    }

    @Test func debouncesSameAppForTenMinutes() {
        var detector = CallDetector()
        let zoom = [proc("us.zoom.xos")]
        #expect(detector.update(processes: zoom, now: t0, isRecording: false).count == 1)
        #expect(detector.update(processes: [], now: t0.addingTimeInterval(60), isRecording: false).isEmpty)
        #expect(detector.update(processes: zoom, now: t0.addingTimeInterval(120), isRecording: false).isEmpty)
        #expect(detector.update(processes: [], now: t0.addingTimeInterval(130), isRecording: false).isEmpty)
        #expect(detector.update(processes: zoom, now: t0.addingTimeInterval(601), isRecording: false).count == 1)
    }

    @Test func helperProcessesCountAsOneApp() {
        var detector = CallDetector()
        let chrome = [proc("com.google.Chrome.helper", pid: 5), proc("com.google.Chrome", pid: 4)]
        #expect(detector.update(processes: chrome, now: t0, isRecording: false).count == 1)
    }

    @Test func silentWhileRecordingAndStartedBeforeRecordingIsNotAnnounced() {
        var detector = CallDetector()
        let zoom = [proc("us.zoom.xos")]
        #expect(detector.update(processes: zoom, now: t0, isRecording: true).isEmpty)
        // Recording ended while the call continues: not a new transition.
        #expect(detector.update(processes: zoom, now: t0.addingTimeInterval(5), isRecording: false).isEmpty)
    }

    @Test func differentAppsAreIndependent() {
        var detector = CallDetector()
        #expect(detector.update(processes: [proc("us.zoom.xos")], now: t0, isRecording: false).count == 1)
        let both = detector.update(
            processes: [proc("us.zoom.xos"), proc("com.apple.FaceTime")], now: t0.addingTimeInterval(3), isRecording: false)
        #expect(both.map(\.name) == ["FaceTime"])
    }
}

@MainActor
struct CallDetectionMonitorTests {
    private final class FakeReader: AudioProcessReading, @unchecked Sendable {
        var processes: [AudioProcessSnapshot] = []
        func processesUsingInput() -> [AudioProcessSnapshot] { processes }
    }

    private final class Clock: @unchecked Sendable {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        func advance(_ seconds: TimeInterval) { date = date.addingTimeInterval(seconds) }
    }

    private final class Flag {
        var recording = false
        var stops = 0
    }

    @MainActor private struct Rig {
        let monitor: CallDetectionMonitor
        let settings: CallDetectionSettings
        let reader = FakeReader()
        let presenter = FakeSuggestionPresenter()
        let clock = Clock()
        let flag = Flag()

        init(extraApps: [CallApp] = []) throws {
            let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
            let settings = CallDetectionSettings(defaults: defaults)
            self.settings = settings
            let flag = flag
            let clock = clock
            monitor = CallDetectionMonitor(
                settings: settings, reader: reader, presenter: presenter, isRecording: { flag.recording },
                stopRecording: {
                    flag.stops += 1
                    flag.recording = false
                },
                ownBundleID: nil, extraApps: { extraApps }, now: { clock.date })
        }

        func zoom(_ using: Bool) {
            reader.processes = using ? [AudioProcessSnapshot(bundleID: "us.zoom.xos", pid: 9)] : []
        }
    }

    @Test func pollShowsPopupRespectingSetting() async throws {
        let rig = try Rig()
        #expect(rig.settings.isEnabled)  // default on
        #expect(rig.settings.stopWhenCallEnds)
        rig.settings.isEnabled = false
        rig.settings.stopWhenCallEnds = false
        rig.zoom(true)
        await rig.monitor.poll()
        #expect(rig.presenter.shown.isEmpty)
        rig.settings.isEnabled = true
        await rig.monitor.poll()
        await rig.monitor.poll()
        #expect(rig.presenter.shown.map(\.title) == ["Meeting detected in Zoom"])
        #expect(rig.presenter.shown.first?.action == .startNotes)
    }

    @Test func popupIsHiddenWhenAppReleasesMicrophone() async throws {
        let rig = try Rig()
        rig.zoom(true)
        await rig.monitor.poll()
        #expect(rig.presenter.dismissed.isEmpty)
        rig.zoom(false)
        await rig.monitor.poll()
        #expect(rig.presenter.dismissed == ["call.us.zoom.xos"])
        await rig.monitor.poll()
        #expect(rig.presenter.dismissed.count == 1)
    }

    @Test func extraAppsTriggerDetection() async throws {
        let rig = try Rig(extraApps: [CallApp(id: "com.apple.QuickTimePlayerX", name: "QuickTime", isBrowser: false)])
        rig.reader.processes = [AudioProcessSnapshot(bundleID: "com.apple.QuickTimePlayerX", pid: 3)]
        await rig.monitor.poll()
        #expect(rig.presenter.shown.map(\.title) == ["Meeting detected in QuickTime"])
    }

    @Test func stopsWhenCallEndsAfterGraceOnlyWhenSettingOn() async throws {
        for enabled in [true, false] {
            let rig = try Rig()
            rig.settings.stopWhenCallEnds = enabled
            rig.flag.recording = true
            rig.zoom(true)
            await rig.monitor.poll()
            rig.zoom(false)
            rig.clock.advance(10)
            await rig.monitor.poll()
            #expect(rig.flag.stops == 0)
            rig.clock.advance(10)
            await rig.monitor.poll()
            await rig.monitor.poll()
            #expect(rig.flag.stops == (enabled ? 1 : 0))
            #expect(rig.presenter.shown.contains(.callEnded) == enabled)
        }
    }

    @Test func recordingWithoutACallNeverAutoStops() async throws {
        let rig = try Rig()
        rig.flag.recording = true
        for _ in 0..<5 {
            rig.clock.advance(30)
            await rig.monitor.poll()
        }
        #expect(rig.flag.stops == 0)
        #expect(rig.presenter.shown.isEmpty)
    }

    @Test func autoStopWorksEvenWhenOfferingIsOff() async throws {
        let rig = try Rig()
        rig.settings.isEnabled = false
        rig.flag.recording = true
        rig.zoom(true)
        await rig.monitor.poll()
        rig.zoom(false)
        rig.clock.advance(20)
        await rig.monitor.poll()
        #expect(rig.flag.stops == 1)
    }
}
