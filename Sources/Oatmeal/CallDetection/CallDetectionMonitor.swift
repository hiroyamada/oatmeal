import Foundation
import os

/// Polls Core Audio every few seconds (off the main thread). Offers to start notes when a known call app
/// starts using the microphone, hides that offer when the app lets go of the microphone, and stops the
/// recording when a call-linked recording's call ends.
@MainActor
final class CallDetectionMonitor {
    private let settings: CallDetectionSettings
    private let reader: any AudioProcessReading
    private let presenter: any SuggestionPresenting
    private let isRecording: @MainActor () -> Bool
    private let stopRecording: @MainActor () -> Void
    private let now: @Sendable () -> Date
    private let interval: Duration
    private let ownBundleID: String?
    private let extraApps: @Sendable () -> [CallApp]
    private var detector: CallDetector
    private var callEnd: CallEndDetector
    /// Apps whose popup is (or was) on screen, so it can be hidden when they release the microphone.
    private var offered: Set<CallApp> = []
    private var lastCallAppIDs: [String] = []
    private var task: Task<Void, Never>?
    private let logger = Logger(category: "CallDetection")

    init(
        settings: CallDetectionSettings, reader: any AudioProcessReading, presenter: any SuggestionPresenting,
        isRecording: @escaping @MainActor () -> Bool, stopRecording: @escaping @MainActor () -> Void,
        ownBundleID: String? = AppInfo.bundleID, interval: Duration = .seconds(3),
        extraApps: @escaping @Sendable () -> [CallApp] = { CallAppCatalog.configuredExtraApps() },
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.settings = settings
        self.reader = reader
        self.presenter = presenter
        self.isRecording = isRecording
        self.stopRecording = stopRecording
        self.interval = interval
        self.ownBundleID = ownBundleID
        self.extraApps = extraApps
        self.now = now
        detector = CallDetector(ownBundleID: ownBundleID)
        callEnd = CallEndDetector()
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.poll()
                try? await Task.sleep(for: self?.interval ?? .seconds(3))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// One poll. Does nothing (and reads nothing) while both call-detection features are off.
    func poll() async {
        let offerStarts = settings.isEnabled
        let stopWhenEnded = settings.stopWhenCallEnds
        guard offerStarts || stopWhenEnded else {
            // Forget state so turning a feature back on while a call is running behaves like a fresh start.
            reset()
            return
        }
        let reader = reader
        let processes = await Task.detached(priority: .utility) { reader.processesUsingInput() }.value
        let moment = now()
        let recording = isRecording()
        detector.extraApps = extraApps()
        let announced = detector.update(processes: processes, now: moment, isRecording: recording)
        let using = detector.appsUsingMic
        if !using.isEmpty { lastCallAppIDs = using.map(\.id).sorted() }

        if offerStarts {
            for app in announced {
                logger.info("Call app started using the microphone: \(app.id, privacy: .public)")
                presenter.show(.callDetected(app))
                offered.insert(app)
            }
        }
        // The call app let go of the microphone: the offer is stale.
        for app in offered.subtracting(using) {
            presenter.dismiss(identifier: StartSuggestion.callIdentifier(for: app))
            offered.remove(app)
        }

        guard stopWhenEnded else {
            callEnd = CallEndDetector()
            return
        }
        if callEnd.update(callAppsUsingMic: using, isRecording: recording, now: moment) {
            logger.info("Call ended; stopping recording. Last call apps: \(self.lastCallAppIDs.joined(separator: ","), privacy: .public)")
            stopRecording()
            presenter.show(.callEnded)
        }
    }

    private func reset() {
        for app in offered { presenter.dismiss(identifier: StartSuggestion.callIdentifier(for: app)) }
        offered = []
        detector = CallDetector(ownBundleID: ownBundleID)
        callEnd = CallEndDetector()
    }
}
