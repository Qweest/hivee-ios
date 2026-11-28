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
/// Registration follows the system setting. Permission is asked for once, when a room first
/// connects, since that is when a notification starts to mean something. While notifications are
/// allowed the device stays registered; once they are turned off in Settings, the token is deleted
/// here and on the server, so the server stops learning when messages arrive.
@MainActor
final class PushRegistration {
    private let runtime: EngineRuntime
    private let rooms: ChatRoomStore
    private var isAsking = false
    private var roomChanges: AnyCancellable?
    private let logger = Logger(subsystem: "Hivee", category: "Notifications")
    private var token: PushToken?
    /// The token the engine last accepted in this run; registering again on each activation isn't needed.
    private var registeredToken: PushToken?
    private var pendingVerification: PushVerification?
    private var engineRunning = false
    private var working = false
    private var stateChanges: AnyCancellable?

    init(runtime: EngineRuntime, rooms: ChatRoomStore) {
        self.runtime = runtime
        self.rooms = rooms
        stateChanges = runtime.$state.sink { [weak self] state in
            guard let self else { return }
            if case .running = state { engineRunning = true } else { engineRunning = false }
            // Each start or return to the foreground checks the setting, which may have changed in
            // Settings meanwhile; a token or code that arrived while suspended goes through too.
            if engineRunning { Task { await self.followSetting(); self.flush() } }
        }
        roomChanges = rooms.$states
            .map { $0.values.contains(.ready) }
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] _ in Task { await self?.followSetting() } }
    }

    /// Registers, asks or unregisters to match the system's notification setting.
    private func followSetting() async {
        guard engineRunning else { return }
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            UIApplication.shared.registerForRemoteNotifications()
        case .denied:
            await unregister()
        case .notDetermined:
            // Asked once, the first time a room has someone in it.
            guard rooms.states.values.contains(.ready), !isAsking else { return }
            isAsking = true
            let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            isAsking = false
            logger.info("Notification permission granted: \(granted, privacy: .public)")
            if granted { UIApplication.shared.registerForRemoteNotifications() } else { await unregister() }
        @unknown default:
            break
        }
    }

    /// Deletes the saved token, if any, here and on the notification server.
    private func unregister() async {
        token = nil
        pendingVerification = nil
        // A registration already sent finishes first, so the deletion comes after it.
        while working { try? await Task.sleep(for: .milliseconds(50)) }
        registeredToken = nil
        guard let saved = try? NotificationWire.token(await runtime.command(NotificationWire.tokenCommand)),
              let token = saved.token else { return }
        do {
            try NotificationWire.validateOK(await runtime.command(NotificationWire.deleteCommand(token)))
            logger.info("Notifications are off; token deleted")
        } catch {
            logger.error("Deleting the notification token failed: \(error.localizedDescription, privacy: .public)")
        }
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
                // Notifications were turned off since this registration was queued.
                guard self.token == token else { return }
                let status = try NotificationWire.status(await runtime.command(NotificationWire.registerCommand(token)))
                registeredToken = token
                logger.info("Notification token registered: \(String(describing: status), privacy: .public)")
            }
            if let verification = pendingVerification {
                pendingVerification = nil
                do {
                    try NotificationWire.validateOK(await runtime.command(NotificationWire.verifyCommand(token, verification)))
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
