import AppKit
import Observation
import os

/// Top-level UI state shared by the menu bar and the meeting window.
@MainActor
@Observable
final class AppState {
    private(set) var isRecording = false
    /// Set when the meeting folder could not be created or written; recording continues without saving.
    private(set) var storageError: String?
    /// True while the first-run consent notice is shown; recording starts once it is confirmed.
    var isOnboardingPresented = false

    let debugSettings: DebugSettings
    let capture: CaptureController
    let transcript: TranscriptStore
    let transcriptionSettings: TranscriptionSettings
    let audioSettings: AudioSettings
    let retranscription: RetranscriptionController
    let localeCatalog: SpeechLocaleCatalog
    let models: SpeechModelManager
    let library: MeetingLibrary
    let calendarSettings: CalendarSettings
    let callDetectionSettings: CallDetectionSettings
    let permissions: PermissionsModel
    let titleSettings: MeetingTitleSettings
    let titler: MeetingTitler
    /// Bumped to ask the UI to open the meeting window (the model has no access to `openWindow`).
    private(set) var windowRequests = 0

    @ObservationIgnored private let session: TranscriptionSession
    @ObservationIgnored private let engineFactory: TranscriptionEngineFactory
    @ObservationIgnored private let logger = Logger(category: "App")
    /// Start/stop operations run strictly in order.
    @ObservationIgnored private var lifecycle: Task<Void, Never>?
    @ObservationIgnored private var persistence: TranscriptPersistence?
    @ObservationIgnored private var recordingFolder: URL?
    @ObservationIgnored private var terminationObserver: (any NSObjectProtocol)?
    @ObservationIgnored private let titleResolver: MeetingTitleResolver
    @ObservationIgnored private var startSuggester: StartSuggester?
    @ObservationIgnored private var callMonitor: CallDetectionMonitor?
    @ObservationIgnored private var suggestionPanel: SuggestionPanelController?

    init(library: MeetingLibrary = MeetingLibrary(), audioSettings: AudioSettings = AudioSettings()) {
        let settings = DebugSettings()
        let transcriptionSettings = TranscriptionSettings()
        let catalog = SpeechLocaleCatalog()
        let models = SpeechModelManager()
        let store = TranscriptStore()
        let factory = TranscriptionEngineFactory.keychainBacked()
        let preparer = EngineAwareModelPreparer(factory: factory, models: models)
        engineFactory = factory
        let session = TranscriptionSession(
            store: store, models: preparer,
            resolveLocale: { await catalog.resolve(identifier: transcriptionSettings.localeIdentifier) },
            makeEngine: { factory.makeEngine() })
        debugSettings = settings
        self.transcriptionSettings = transcriptionSettings
        self.audioSettings = audioSettings
        retranscription = RetranscriptionController(
            models: preparer,
            resolveLocale: { await catalog.resolve(identifier: transcriptionSettings.localeIdentifier) },
            engineName: factory.engineName, makeEngine: { factory.makeEngine() })
        localeCatalog = catalog
        self.models = models
        transcript = store
        self.session = session
        self.library = library
        capture = CaptureController(debugSettings: settings, transcription: session)
        let calendarService = EventKitCalendarService()
        let calendarSettings = CalendarSettings()
        self.calendarSettings = calendarSettings
        callDetectionSettings = CallDetectionSettings()
        titleResolver = MeetingTitleResolver(settings: calendarSettings, calendar: calendarService)
        permissions = PermissionsModel(
            calendarService: calendarService, models: models,
            resolveLocale: { await catalog.resolve(identifier: transcriptionSettings.localeIdentifier) })
        let titleSettings = MeetingTitleSettings()
        self.titleSettings = titleSettings
        titler = MeetingTitler(
            generator: AppleFoundationTitleGenerator(), isEnabled: { titleSettings.isEnabled },
            currentTitle: { [library] in library.currentTitle(id: $0) },
            setTitle: { [library] id, title in library.setTitle(title, id: id) })
        library.reload()
        sweepExpiredAudio()
        Task { [titler] in await titler.refreshAvailability() }
        startAutomation(calendarService: calendarService, calendarSettings: calendarSettings)
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.flushForTermination() }
        }
    }

    /// Wires popup actions and starts the calendar and call-detection timers (not under XCTest, where the
    /// app is only a test host).
    private func startAutomation(calendarService: any CalendarService, calendarSettings: CalendarSettings) {
        AppReopenRouter.shared.onReopen = { [weak self] in self?.requestOpenWindow() }
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let panel = SuggestionPanelController()
        panel.onAction = { [weak self] suggestion in
            switch suggestion.action {
            case .startNotes: self?.startFromSuggestion()
            case .openNotes: self?.requestOpenWindow()
            }
        }
        let suggester = StartSuggester(
            settings: calendarSettings, calendar: calendarService, presenter: panel,
            isRecording: { [weak self] in self?.isRecording ?? true })
        let monitor = CallDetectionMonitor(
            settings: callDetectionSettings, reader: CoreAudioProcessReader(), presenter: panel,
            isRecording: { [weak self] in self?.isRecording ?? true },
            stopRecording: { [weak self] in self?.stop() })
        suggester.start()
        monitor.start()
        suggestionPanel = panel
        startSuggester = suggester
        callMonitor = monitor
    }

    func requestOpenWindow() {
        windowRequests += 1
    }

    /// "Start notes" on a popup: start, and open the meeting window so the user can jot notes (it also
    /// holds the consent notice on first run).
    private func startFromSuggestion() {
        start()
        requestOpenWindow()
    }

    func start() {
        guard !isRecording else { return }
        guard audioSettings.hasSeenOnboarding else {
            isOnboardingPresented = true
            return
        }
        isRecording = true
        suggestionPanel?.dismissStartSuggestions()
        logger.info("Start requested")
        enqueue { [self] in
            let event = await titleResolver.currentEvent()
            beginMeeting(event: event)
            await capture.start(recordingFolder: recordingFolder)
            if !capture.isCapturing {
                isRecording = false
                await endMeeting(captureStarted: false)
            }
        }
    }

    /// The user confirmed the consent notice (and chose a retention); start the meeting they asked for.
    func completeOnboarding(retention: AudioRetention) {
        audioSettings.retention = retention
        audioSettings.hasSeenOnboarding = true
        isOnboardingPresented = false
        start()
    }

    func stop() {
        guard isRecording else { return }
        isRecording = false
        logger.info("Stop requested")
        enqueue { [self] in
            await capture.stop()
            await endMeeting(captureStarted: true)
        }
    }

    // MARK: - Meeting persistence

    /// Creates the meeting folder. If a calendar event matches, its title names the folder and the meeting
    /// (the title is known before the folder exists, so nothing has to be renamed) and its attendees go in meta.json.
    private func beginMeeting(event: CalendarEvent?) {
        storageError = nil
        recordingFolder = nil
        let locale = transcriptionSettings.localeIdentifier ?? localeCatalog.defaultLocale?.identifier
        do {
            let document = try library.beginLive(
                title: event?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? MeetingFolderName.defaultTitle,
                startedAt: Date(), localeIdentifier: locale, engines: [engineFactory.engineName],
                attendees: event?.hasOtherAttendees == true ? event?.attendees : nil)
            if audioSettings.retention != .never { recordingFolder = document.folder }
            let log = try TranscriptLog(url: MeetingFiles.transcriptURL(in: document.folder))
            let persistence = TranscriptPersistence(log: log)
            self.persistence = persistence
            transcript.onSegmentFinalized = { [weak self] segment in
                persistence.submit(segment)
                self?.syncStreamOffsets()
            }
        } catch {
            logger.error("Could not create meeting folder: \(error.localizedDescription)")
            storageError = "Could not save this meeting: \(error.localizedDescription)"
        }
    }

    private func endMeeting(captureStarted: Bool) async {
        transcript.onSegmentFinalized = nil
        await persistence?.finish()
        persistence = nil
        // Recorded offsets win: they describe the audio files that playback aligns.
        let offsets = session.streamOffsets.merging(capture.recordedOffsets) { _, recorded in recorded }
        recordingFolder = nil
        let kept = library.finishLive(
            segments: transcript.segments.filter(\.isFinal), endedAt: Date(), streamOffsets: offsets,
            captureStarted: captureStarted)
        if let kept { startAutoTitle(for: kept) }
    }

    /// Names a kept meeting in the background (never delays the lifecycle queue).
    private func startAutoTitle(for meeting: MeetingDocument) {
        let input = MeetingTitleInput(
            segments: meeting.segments, scratch: meeting.scratch, localeIdentifier: meeting.meta.localeIdentifier)
        let id = meeting.id
        Task { [titler] in await titler.autoTitle(meetingID: id, input: input) }
    }

    /// Records per-stream start offsets in meta.json once they are known.
    private func syncStreamOffsets() {
        let offsets = session.streamOffsets
        library.live?.updateMeta { $0.streamOffsets = offsets }
    }

    /// Best effort on quit: save scratch and metadata. Segments still queued for the writer may be lost.
    private func flushForTermination() {
        capture.finishRecordingForTermination()
        if let live = library.live {
            let offsets = session.streamOffsets
            live.updateMeta {
                $0.endedAt = Date()
                $0.streamOffsets = offsets
            }
        }
        library.flushAll()
    }

    /// Deletes expired audio (when retention is 30 days) off the main thread, then refreshes the list.
    private func sweepExpiredAudio() {
        let root = library.repository.root
        let retention = audioSettings.retention
        Task {
            await Task.detached { RetentionSweeper(root: root).sweep(retention: retention) }.value
        }
    }

    private func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = lifecycle
        lifecycle = Task {
            await previous?.value
            await operation()
        }
    }
}
