import Foundation

/// Runs `action` once after a quiet period; `flush()` runs it immediately if one is pending.
@MainActor
final class DebouncedAction {
    private let delay: Duration
    private let sleep: @Sendable (Duration) async throws -> Void
    private let action: @MainActor () -> Void
    private var pending: Task<Void, Never>?

    init(
        delay: Duration,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        action: @escaping @MainActor () -> Void
    ) {
        self.delay = delay
        self.sleep = sleep
        self.action = action
    }

    var isPending: Bool { pending != nil }

    func schedule() {
        pending?.cancel()
        let delay = delay
        let sleep = sleep
        pending = Task { [weak self] in
            do { try await sleep(delay) } catch { return }
            guard !Task.isCancelled else { return }
            self?.fire()
        }
    }

    func flush() {
        guard pending != nil else { return }
        fire()
    }

    private func fire() {
        pending?.cancel()
        pending = nil
        action()
    }
}
