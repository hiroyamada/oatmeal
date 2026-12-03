import AVFAudio
import EventKit

/// Authorization state of one permission, for display in onboarding and Settings.
enum PermissionStatus: Equatable, Sendable {
    case granted
    case denied
    case notDetermined

    var label: String {
        switch self {
        case .granted: return "Allowed"
        case .denied: return "Denied"
        case .notDetermined: return "Not asked yet"
        }
    }

    init(_ status: EKAuthorizationStatus) {
        switch status {
        case .fullAccess: self = .granted
        case .notDetermined: self = .notDetermined
        default: self = .denied  // denied, restricted, write-only (not enough to read events)
        }
    }

    init(_ permission: AVAudioApplication.recordPermission) {
        switch permission {
        case .granted: self = .granted
        case .undetermined: self = .notDetermined
        default: self = .denied
        }
    }
}
