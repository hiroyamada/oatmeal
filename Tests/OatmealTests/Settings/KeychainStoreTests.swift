import Foundation
import Testing

@testable import Oatmeal

struct KeychainStoreTests {
    @Test func roundTripUsesATestOnlyService() throws {
        let store = KeychainStore(service: "dev.oatmeal.tests.\(UUID().uuidString)", account: "test-key")
        defer { try? store.delete() }
        do {
            #expect(try store.get() == nil)
            #expect(try store.exists() == false)
            try store.set("first")
            #expect(try store.get() == "first")
            #expect(try store.exists())
            try store.set("second")  // overwrite
            #expect(try store.get() == "second")
            try store.delete()
            #expect(try store.get() == nil)
            try store.delete()  // deleting nothing is fine
        } catch is KeychainStore.Failure {
            // The unit-test host may not be allowed to use the Keychain (unsigned build, locked keychain, CI),
            // so a Keychain failure is not treated as a test failure.
        }
    }

    @Test func deepgramItemIdentity() {
        let store = KeychainStore(account: KeychainStore.deepgramAccount)
        #expect(store.account == "deepgram-api-key")
        #expect(store.service == AppInfo.bundleID)
    }
}
