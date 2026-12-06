import AppKit

/// Routes "launched again" to the app state, and switches the app between a menu-bar-only agent and a regular app
/// (Dock + Cmd+Tab) depending on whether one of its real windows is open.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var observers: [any NSObjectProtocol] = []

    /// Launching the app again (Finder, Spotlight, `open`) while it runs opens the meeting window.
    @MainActor
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        AppReopenRouter.shared.onReopen?()
        return true
    }

    @MainActor
    func applicationDidFinishLaunching(_ notification: Notification) {
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification] {
            observers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { _ in
                    MainActor.assumeIsolated { ActivationPolicyUpdater.update() }
                })
        }
        observers.append(
            center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
                let closing = note.object as? NSWindow
                MainActor.assumeIsolated { ActivationPolicyUpdater.update(excluding: closing) }
            })
    }
}
