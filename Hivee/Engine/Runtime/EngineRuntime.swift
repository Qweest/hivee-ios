#if os(iOS)
import Foundation
import Combine
import OSLog

@MainActor
final class EngineRuntime: ObservableObject {
    enum State: Equatable {
        case stopped, starting, suspending, initialized(EngineProfile?), running(EngineProfile), suspended, failed(String)
    }
    @Published private(set) var state: State = .stopped
    /// Services subscribe here; screens never consume the C event queue.
    let events = PassthroughSubject<EngineReply, Never>()
    private let worker = EngineWorker()
    private let logger = Logger(subsystem: "Hivee", category: "Engine")
    private var receiver: Task<Void, Never>?
    private var lifecycle: Task<Void, Never>?
    private var handoffRefresh: Task<Void, Never>?
    private var desiredActive = false
    private var appliedActive: Bool?

    func setActive(_ active: Bool) {
        desiredActive = active
        guard lifecycle == nil else { return }
        lifecycle = Task {
            while appliedActive != desiredActive {
                let next = desiredActive
                if await transition(active: next) {
                    appliedActive = next
                } else {
                    // Leave the state unapplied so the next request retries. Stop unless
                    // a different request arrived during the failed transition.
                    appliedActive = nil
                    if desiredActive == next { break }
                }
            }
            lifecycle = nil
        }
    }

    /// Suspends the engine and returns once it has settled, its store closed, so the app can be
    /// frozen safely right after.
    func suspendAndWait() async {
        setActive(false)
        while let lifecycle { await lifecycle.value }
    }

    func command(_ text: String) async throws -> EngineReply {
        switch state {
        case .initialized, .running: return try await worker.send(text)
        default: throw EngineFailure.unavailable
        }
    }

    /// Returns whether the transition completed.
    private func transition(active: Bool) async -> Bool {
        do {
            if active {
                state = .starting
                await claimDatabase()
                let profile = try await worker.activate()
                state = profile.map(State.running) ?? .initialized(nil)
                logger.info("Engine initialized; active profile present: \(profile != nil, privacy: .public)")
                if profile != nil { startReceiver() }
#if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--engine-probe") {
                    // Startup and lifecycle proof using the automatically created or saved profile.
                    _ = try await worker.initialize()
                    _ = try await worker.initialize()
                    let before = try await worker.send("/u").activeProfile()
                    await stopReceiver()
                    try await worker.suspend()
                    let after = try await worker.activate()
                    guard before == after else { throw EngineFailure.unsupportedResponse }
                    if after != nil { startReceiver() }
                    print("HIVEE_ENGINE_PROBE_OK initialization=idempotent profile=\(after == nil ? "none" : "existing") suspend_resume=ok")
                }
#endif
            } else {
                state = .suspending
                handoffRefresh?.cancel()
                handoffRefresh = nil
                EngineHandoff.setApp(.suspending)
                await stopReceiver()
                try await worker.suspend()
                EngineHandoff.setApp(.suspended)
                state = .suspended
            }
            return true
        } catch {
            await stopReceiver()
            state = .failed(error.localizedDescription)
            logger.error("Engine lifecycle failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Waits briefly for a notification extension still using the database, then marks the app's
    /// engine active and keeps that mark fresh while it runs.
    private func claimDatabase() async {
        // Claim first: an extension that starts after this backs off, and one already working stops
        // at its next check and closes the database. Only one stuck in a long relay call keeps it.
        EngineHandoff.setApp(.active)
        for _ in 0..<100 where EngineHandoff.extensionBusy {
            try? await Task.sleep(for: .milliseconds(100))
        }
        handoffRefresh?.cancel()
        handoffRefresh = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: EngineHandoff.appRefresh)
                if !Task.isCancelled { EngineHandoff.setApp(.active) }
            }
        }
    }

    private func startReceiver() {
        guard receiver == nil else { return }
        receiver = Task { [weak self, worker] in
            while !Task.isCancelled {
                do {
                    if let event = try await worker.poll(), !Task.isCancelled { self?.events.send(event) }
                } catch {
                    // Unsupported individual events must not stop reception or expose payloads in logs.
                    self?.logger.error("Engine event could not be decoded")
                }
                do { try await Task.sleep(for: .milliseconds(10)) } catch { break }
            }
        }
    }

    private func stopReceiver() async {
        let task = receiver
        receiver = nil
        task?.cancel()
        await task?.value
    }
}
#endif
