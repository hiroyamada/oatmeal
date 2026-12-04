import AVFAudio
import Foundation
import os

/// Cloud transcription over Deepgram's streaming websocket (Nova-3). Opt-in and bring-your-own-key:
/// audio leaves the Mac. The key is read from the Keychain at `start` and never logged.
actor DeepgramEngine: TranscriptionEngine {
    /// Name recorded in `meta.json`.
    nonisolated static let name = "Deepgram (\(DeepgramQuery.model))"
    /// Send a KeepAlive when no audio went out for this long (Deepgram closes after ~10 s of silence).
    static let keepAliveAfter: Duration = .seconds(8)
    /// How long `finish()` waits for the server's last results after `CloseStream`.
    static let drainTimeout: Duration = .seconds(5)
    private static let handshakeTimeout: Duration = .seconds(10)

    private let apiKey: @Sendable () throws -> String?
    private let logger = Logger(category: "Deepgram")
    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var converter: AudioFormatConverter?
    private var events: AsyncStream<TranscriptEvent>.Continuation?
    private var receiveTask: Task<Void, Never>?
    private var keepAliveTask: Task<Void, Never>?
    private var lastSend = ContinuousClock.now
    private var loggedSendFailure = false

    init(apiKey: @escaping @Sendable () throws -> String?) {
        self.apiKey = apiKey
    }

    func start(locale: Locale) async throws -> AsyncStream<TranscriptEvent> {
        guard let key = try apiKey()?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else {
            throw TranscriptionError.missingAPIKey
        }
        guard let format = PCM16Encoder.deepgramFormat else { throw TranscriptionError.noCompatibleAudioFormat }
        var request = URLRequest(url: try DeepgramQuery(locale: locale).url())
        request.setValue("Token \(key)", forHTTPHeaderField: "Authorization")

        let session = URLSession(configuration: .ephemeral)
        let socket = session.webSocketTask(with: request)
        socket.resume()
        do {
            try await Self.awaitHandshake(socket)
        } catch {
            let status = (socket.response as? HTTPURLResponse)?.statusCode
            socket.cancel(with: .goingAway, reason: nil)
            session.invalidateAndCancel()
            logger.error("Handshake failed (HTTP \(status ?? 0))")
            throw TranscriptionError.cloudFailed(Self.handshakeMessage(status: status, detail: error.localizedDescription))
        }
        self.session = session
        self.socket = socket
        converter = AudioFormatConverter(outputFormat: format)
        lastSend = .now

        let (stream, continuation) = AsyncStream.makeStream(of: TranscriptEvent.self)
        events = continuation
        let log = logger
        receiveTask = Task { await Self.receiveLoop(socket: socket, events: continuation, logger: log) }
        keepAliveTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self else { return }
                await self.sendKeepAliveIfIdle()
            }
        }
        logger.info("Connected to Deepgram (language \(DeepgramQuery(locale: locale).language, privacy: .public))")
        return stream
    }

    func feed(_ chunk: AudioChunk) async {
        guard let socket, let converter else { return }
        do {
            guard let buffer = try converter.convert(chunk), let data = PCM16Encoder.data(from: buffer) else { return }
            lastSend = .now
            try await socket.send(.data(data))
        } catch {
            if !loggedSendFailure {
                loggedSendFailure = true
                logger.error("Dropping audio: \(error.localizedDescription)")
            }
        }
    }

    func finish() async {
        keepAliveTask?.cancel()
        keepAliveTask = nil
        guard let socket else {
            events?.finish()
            events = nil
            return
        }
        self.socket = nil
        try? await socket.send(.string(#"{"type":"CloseStream"}"#))
        // Wait (bounded) for the server to flush its last results and close.
        if let receiveTask {
            let timeout = Task {
                try? await Task.sleep(for: Self.drainTimeout)
                if !Task.isCancelled { socket.cancel(with: .normalClosure, reason: nil) }
            }
            await receiveTask.value
            timeout.cancel()
        }
        socket.cancel(with: .normalClosure, reason: nil)
        session?.finishTasksAndInvalidate()
        session = nil
        receiveTask = nil
        converter = nil
        events?.finish()
        events = nil
    }

    private func sendKeepAliveIfIdle() async {
        guard let socket, ContinuousClock.now - lastSend >= Self.keepAliveAfter else { return }
        lastSend = .now
        try? await socket.send(.string(#"{"type":"KeepAlive"}"#))
    }

    // MARK: - Connection helpers

    /// A websocket task only fails once it is used, so ping to learn whether the upgrade (and the key) was accepted.
    private static func awaitHandshake(_ socket: URLSessionWebSocketTask) async throws {
        let timeout = Task {
            try? await Task.sleep(for: handshakeTimeout)
            if !Task.isCancelled { socket.cancel(with: .goingAway, reason: nil) }
        }
        defer { timeout.cancel() }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            socket.sendPing { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    static func handshakeMessage(status: Int?, detail: String) -> String {
        switch status {
        case 401, 403: return "the API key was rejected (HTTP \(status ?? 0)). Check the key in Settings > Transcription."
        case let status? where status >= 400:
            return "the server refused the connection (HTTP \(status)). The selected language may not be supported."
        default: return "could not connect (\(detail))."
        }
    }

    private static func receiveLoop(
        socket: URLSessionWebSocketTask, events: AsyncStream<TranscriptEvent>.Continuation, logger: Logger
    ) async {
        loop: while !Task.isCancelled {
            do {
                let data: Data
                switch try await socket.receive() {
                case let .data(bytes): data = bytes
                case let .string(text): data = Data(text.utf8)
                @unknown default: continue loop
                }
                switch DeepgramMessage.decode(data) {
                case let .transcript(event): events.yield(event)
                case let .error(message): logger.error("Deepgram reported an error: \(message, privacy: .public)")
                case .ignored: break
                }
            } catch {
                let code = socket.closeCode
                if code == .normalClosure || code == .goingAway {
                    logger.info("Deepgram closed the stream")
                } else {
                    // 1008 is a policy violation, typically a bad key.
                    logger.error("Deepgram stream ended (close code \(code.rawValue)): \(error.localizedDescription)")
                }
                break loop
            }
        }
        events.finish()
    }
}
