import AppKit

/// Shows the app in the Dock and Cmd+Tab while one of its real windows (meeting window, Settings) is open,
/// and goes back to a menu-bar-only agent when the last one closes.
@MainActor
enum ActivationPolicyUpdater {
    static func update(excluding closing: NSWindow? = nil) {
        let hasRealWindow = NSApp.windows.contains { window in
            window !== closing && window.isVisible && isRealWindow(window)
        }
        let wanted: NSApplication.ActivationPolicy = hasRealWindow ? .regular : .accessory
        guard NSApp.activationPolicy() != wanted else { return }
        NSApp.setActivationPolicy(wanted)
        if wanted == .regular { NSApp.activate() }
    }

    /// Titled windows that can become main. Excludes the menu bar extra's panel and status item windows.
    private static func isRealWindow(_ window: NSWindow) -> Bool {
        window.styleMask.contains(.titled) && window.canBecomeMain && !(window is NSPanel)
    }
}
