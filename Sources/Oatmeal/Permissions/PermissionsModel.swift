import AVFAudio
import Foundation
import Observation
import os

/// Current permission statuses and the actions to request them, for onboarding and Settings.
@MainActor
@Observable
final class PermissionsModel {
    private(set) var microphone: PermissionStatus = .notDetermined
    private(set) var calendar: PermissionStatus = .notDetermined

    let models: SpeechModelManager
    @ObservationIgnored private let calendarService: any CalendarService
    @ObservationIgnored private let resolveLocale: @MainActor () async -> Locale
    @ObservationIgnored private let logger = Logger(category: "Permissions")

    init(
        calendarService: any CalendarService, models: SpeechModelManager,
        resolveLocale: @escaping @MainActor () async -> Locale
    ) {
        self.calendarService = calendarService
        self.models = models
        self.resolveLocale = resolveLocale
        refreshSynchronous()
    }

    /// Re-reads every status. Call when a view appears and when the app becomes active again.
    func refresh() async {
        refreshSynchronous()
        await models.refreshInstalled(locale: await resolveLocale())
    }

    private func refreshSynchronous() {
        microphone = PermissionStatus(AVAudioApplication.shared.recordPermission)
        calendar = calendarService.authorization
    }

    func requestMicrophone() async {
        _ = await AVAudioApplication.requestRecordPermission()
        await refresh()
    }

    @discardableResult
    func requestCalendar() async -> Bool {
        let granted = await calendarService.requestAccess()
        await refresh()
        return granted
    }

    /// Downloads the on-device speech model for the current language, if needed. Progress is on `models`.
    func prepareSpeechModel() async {
        let locale = await resolveLocale()
        do {
            try await models.prepare(locale: locale)
        } catch {
            logger.error("Speech model download failed: \(error.localizedDescription)")
        }
    }
}
