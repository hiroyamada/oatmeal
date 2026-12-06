import SwiftUI

/// The app used as the unit-test host: no state, no windows, no menu bar item.
struct TestHostApp: App {
    var body: some Scene {
        Settings { EmptyView() }
    }
}
