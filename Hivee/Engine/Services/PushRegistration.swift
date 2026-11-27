#if os(iOS)
import Combine
import OSLog
import UIKit
import UserNotifications

/// Registers this device with Hivee's notification server through the engine: the Apple push token
/// goes to the engine, the server answers with one silent push carrying a code, and the code goes
/// back to the engine, which makes the token active. The engine keeps the token and its status in
/// its own database and turns notifications on for every room once the token is active.
///
/// Only Debug builds ask for it for now: until the notification extension exists, every message
/// push shows the server's placeholder text instead of the message.
@MainActor
final class PushRegistration {
    private let runtime: EngineRuntime
    private let logger = Logger(subsystem: "Hivee", category: "Notifications")
    private var token: PushToken?
    /// The token the engine last accepted in this run; registering again on each activation isn't needed.
    private var registeredToken: PushToken?
    private var pendingVerification: PushVerification?
    private var engineRunning = false
    private var working = false
    private var stateChanges: AnyCancellable?

    init(runtime: EngineRuntime) {
        self.runtime = runtime
        stateChanges = runtime.$state.sink { [weak self] state in
            guard let self else { return }
            if case .running = state { engineRunning = true } else { engineRunning = false }
            // A token or code that arrived while the engine was suspended goes through now.
            if engineRunning { Task { self.flush() } }
        }
    }

    /// Asks for permission to show notifications and for an Apple push token.
    func start() {
#if DEBUG
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            logger.info("Notification permission granted: \(granted, privacy: .public)")
            // The token and the silent verification push work without permission; alerts don't.
            UIApplication.shared.registerForRemoteNotifications()
        }
#endif
    }

    func didReceive(deviceToken: Data) {
        token = PushToken(environment: Self.environment, deviceToken: deviceToken)
        flush()
    }

    /// Returns whether the push was the notification server's verification.
    func didReceive(remoteNotification userInfo: [AnyHashable: Any]) -> Bool {
        guard let verification = NotificationWire.verification(userInfo) else { return false }
        pendingVerification = verification
        flush()
        return true
    }

    private func flush() {
        guard engineRunning, !working, let token,
              registeredToken != token || pendingVerification != nil else { return }
        working = true
        Task {
            await sync(token)
            working = false
            // Something new may have arrived meanwhile; failures wait for the next activation.
            if self.token != token || (pendingVerification != nil && registeredToken == self.token) { flush() }
        }
    }

    private func sync(_ token: PushToken) async {
        do {
            if registeredToken != token {
                let status = try NotificationWire.status(await runtime.command(NotificationWire.registerCommand(token)))
                registeredToken = token
                logger.info("Notification token registered: \(String(describing: status), privacy: .public)")
            }
            if let verification = pendingVerification {
                pendingVerification = nil
                do {
                    try NotificationWire.validateVerification(await runtime.command(NotificationWire.verifyCommand(token, verification)))
                } catch {
                    // Kept for the next activation if the engine was suspended under it.
                    if case EngineFailure.unavailable = error { pendingVerification = verification }
                    throw error
                }
            }
            let saved = try NotificationWire.token(await runtime.command(NotificationWire.tokenCommand))
            logger.info("Notification token \(String(describing: saved.status), privacy: .public) with \(NotificationWire.host(saved.server), privacy: .public)")
        } catch {
            logger.error("Notification registration failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Simulators get development tokens. On a device, the provisioning profile says which
    /// environment the build is signed for; App Store and TestFlight builds carry none and use production.
    private static let environment: PushEnvironment = {
#if targetEnvironment(simulator)
        return .development
#else
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let raw = try? String(contentsOf: url, encoding: .isoLatin1),
              let start = raw.range(of: "<plist"),
              let end = raw.range(of: "</plist>", range: start.upperBound..<raw.endIndex),
              let data = String(raw[start.lowerBound..<end.upperBound]).data(using: .isoLatin1),
              let profile = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let entitlements = profile["Entitlements"] as? [String: Any],
              entitlements["aps-environment"] as? String == "development" else { return .production }
        return .development
#endif
    }()
}
#endif
