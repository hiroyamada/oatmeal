import Foundation
import Testing

@testable import Oatmeal

struct CallEndDetectorTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let zoom: Set<CallApp> = [CallApp(id: "us.zoom.xos", name: "Zoom", isBrowser: false)]

    @discardableResult
    private func step(_ detector: inout CallEndDetector, _ apps: Set<CallApp>, _ recording: Bool, _ offset: TimeInterval) -> Bool {
        detector.update(callAppsUsingMic: apps, isRecording: recording, now: t0.addingTimeInterval(offset))
    }

    @Test func signalsAfterGraceOfSilence() {
        var detector = CallEndDetector(grace: 15)
        #expect(!step(&detector, zoom, true, 0))
        #expect(!step(&detector, [], true, 3))
        #expect(!step(&detector, [], true, 14.9))
        #expect(step(&detector, [], true, 15))
    }

    @Test func signalsOnlyOnce() {
        var detector = CallEndDetector(grace: 15)
        _ = step(&detector, zoom, true, 0)
        #expect(step(&detector, [], true, 20))
        #expect(!step(&detector, [], true, 30))
        #expect(!step(&detector, [], true, 300))
    }

    @Test func blipsShorterThanGraceDoNotSignal() {
        var detector = CallEndDetector(grace: 15)
        _ = step(&detector, zoom, true, 0)
        #expect(!step(&detector, [], true, 10))
        #expect(!step(&detector, zoom, true, 12))
        #expect(!step(&detector, [], true, 25))
        #expect(step(&detector, [], true, 27))
    }

    @Test func recordingThatNeverSawACallNeverSignals() {
        var detector = CallEndDetector(grace: 15)
        for index in 0..<20 {
            #expect(!step(&detector, [], true, Double(index) * 10))
        }
    }

    @Test func resetsWhenRecordingStops() {
        var detector = CallEndDetector(grace: 15)
        _ = step(&detector, zoom, true, 0)
        #expect(step(&detector, [], true, 20))
        #expect(!step(&detector, [], false, 21))
        // A new recording with no call must not inherit the old link.
        #expect(!step(&detector, [], true, 100))
        // A new call-linked recording signals again.
        _ = step(&detector, zoom, true, 110)
        #expect(step(&detector, [], true, 130))
    }

    @Test func callActivityBeforeRecordingDoesNotLink() {
        var detector = CallEndDetector(grace: 15)
        _ = step(&detector, zoom, false, 0)
        #expect(!step(&detector, [], true, 60))
    }
}
