import Testing

@testable import Oatmeal

struct AppInfoTests {
    @Test func nameIsNotEmpty() {
        #expect(!AppInfo.name.isEmpty)
    }

    @Test func bundleIDIsNotEmpty() {
        #expect(!AppInfo.bundleID.isEmpty)
    }
}
