import Foundation

/// Carries "the user launched the app again" from `AppDelegate` to `AppState`, which opens the meeting window.
@MainActor
final class AppReopenRouter {
    static let shared = AppReopenRouter()
    var onReopen: (@MainActor () -> Void)?
}
