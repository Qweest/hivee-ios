#if os(iOS)
import OSLog
import UIKit

/// Receives what iOS delivers only to an app delegate: the Apple push token and silent pushes.
final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Set when the app is created, before any token or push can arrive, including when iOS
    /// launches the app in the background for a push.
    static var pushRegistration: PushRegistration?
    private let logger = Logger(subsystem: "Hivee", category: "Notifications")

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Self.pushRegistration?.didReceive(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        logger.error("Push token unavailable: \(error.localizedDescription, privacy: .public)")
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        let handled = Self.pushRegistration?.didReceive(remoteNotification: userInfo) ?? false
        completionHandler(handled ? .newData : .noData)
    }
}
#endif
