import AppKit

/// Panes of System Settings the app can open.
enum SystemSettingsPane {
    case microphone
    case audioCapture
    case calendars

    var url: URL? {
        switch self {
        case .microphone: return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
        case .audioCapture: return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")
        case .calendars: return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")
        }
    }

    @MainActor func open() {
        guard let url else { return }
        NSWorkspace.shared.open(url)
    }
}
