#if os(iOS)
import OSLog
import UIKit
import UserNotifications

/// Receives what iOS delivers only to an app delegate: the Apple push token and silent pushes. It is
/// also the notification center's delegate, so notifications stay hidden while Hivee is on screen.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Set when the app is created, before any token or push can arrive, including when iOS
    /// launches the app in the background for a push.
    static var pushRegistration: PushRegistration?
    static var notifications: AppNotifications?
    private let logger = Logger(subsystem: "Hivee", category: "Notifications")

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Both answer through completion handlers on the main thread, where iOS calls them: the async
    // forms finished on another thread, and UIKit aborts when a tap's response completes off main.

    /// Hivee on screen already shows the message in its room or as a badge on Home.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }

    /// A tapped notification opens its room, including when the tap launched the app.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        Self.notifications?.open(roomID: response.notification.request.content.userInfo[NotificationWire.roomIDKey] as? String)
        completionHandler()
    }

    /// A process ending holds no database; without this, an app closed while its engine ran would
    /// keep the extension waiting until its `active` mark goes stale.
    func applicationWillTerminate(_ application: UIApplication) {
        EngineHandoff.setApp(.suspended)
    }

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
