import Foundation
import Testing

@testable import Oatmeal

struct DeepgramQueryTests {
    private func items(_ identifier: String) throws -> [String: String] {
        let url = try DeepgramQuery(locale: Locale(identifier: identifier)).url()
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "wss")
        #expect(components.host == "api.deepgram.com")
        #expect(components.path == "/v1/listen")
        return Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    @Test func buildsFixedParameters() throws {
        let query = try items("en_US")
        #expect(query["model"] == "nova-3")
        #expect(query["encoding"] == "linear16")
        #expect(query["sample_rate"] == "16000")
        #expect(query["channels"] == "1")
        #expect(query["interim_results"] == "true")
        #expect(query["punctuate"] == "true")
        #expect(query["smart_format"] == "true")
        #expect(query["endpointing"] == "300")
    }

    @Test func keepsKnownRegionalVariants() throws {
        #expect(try items("en_US")["language"] == "en-US")
        #expect(try items("en-GB")["language"] == "en-GB")
        #expect(try items("pt_BR")["language"] == "pt-BR")
    }

    @Test func dropsOtherRegions() throws {
        #expect(try items("ja_JP")["language"] == "ja")
        #expect(try items("ja")["language"] == "ja")
        #expect(try items("de_DE")["language"] == "de")
    }
}
