import Foundation

/// Entry point. When XCTest hosts the app to run unit tests, starts an empty app instead, so tests never
/// start capture, open windows, or write meetings to the user's real Documents folder.
@main
enum AppMain {
    static func main() {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            TestHostApp.main()
        } else {
            OatmealApp.main()
        }
    }
}
