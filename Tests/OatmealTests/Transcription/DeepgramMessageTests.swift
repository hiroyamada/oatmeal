import Foundation
import Testing

@testable import Oatmeal

struct DeepgramMessageTests {
    private func decode(_ json: String) -> DeepgramMessage {
        DeepgramMessage.decode(Data(json.utf8))
    }

    private func results(final: Bool, start: Double, duration: Double, text: String) -> String {
        """
        {"type":"Results","channel_index":[0,1],"duration":\(duration),"start":\(start),"is_final":\(final),
         "speech_final":false,"channel":{"alternatives":[{"transcript":"\(text)","confidence":0.98,"words":[]}]}}
        """
    }

    @Test func interimResultBecomesVolatileEvent() {
        let message = decode(results(final: false, start: 1.5, duration: 0.75, text: "hello wor"))
        #expect(message == .transcript(TranscriptEvent(text: "hello wor", isFinal: false, start: 1.5, end: 2.25)))
    }

    @Test func finalResultBecomesFinalEvent() {
        let message = decode(results(final: true, start: 4, duration: 2.5, text: "Hello world."))
        #expect(message == .transcript(TranscriptEvent(text: "Hello world.", isFinal: true, start: 4, end: 6.5)))
    }

    @Test func blankTranscriptsAreIgnored() {
        #expect(decode(results(final: false, start: 0, duration: 1, text: "")) == .ignored)
        #expect(decode(results(final: true, start: 0, duration: 1, text: "  ")) == .ignored)
    }

    @Test func nonResultMessagesAreIgnored() {
        #expect(decode(#"{"type":"Metadata","request_id":"abc","channels":1}"#) == .ignored)
        #expect(decode(#"{"type":"SpeechStarted","channel":[0,1],"timestamp":1.2}"#) == .ignored)
        #expect(decode(#"{"type":"UtteranceEnd","channel":[0,1],"last_word_end":3.1}"#) == .ignored)
        #expect(decode("not json") == .ignored)
    }

    @Test func errorMessagesSurface() {
        #expect(decode(#"{"type":"Error","description":"bad audio","variant":"x"}"#) == .error("bad audio"))
        #expect(decode(#"{"err_code":"INVALID_AUTH","err_msg":"Invalid credentials."}"#) == .error("Invalid credentials."))
    }
}
