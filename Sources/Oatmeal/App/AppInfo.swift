import Foundation

/// App-wide constants. This is the only place the app name appears in Swift code.
enum AppInfo {
    static let name = "Oatmeal"

    /// Bundle identifier, used as the `os.Logger` subsystem.
    static let bundleID: String = Bundle.main.bundleIdentifier ?? "dev.oatmeal.Oatmeal"
}
