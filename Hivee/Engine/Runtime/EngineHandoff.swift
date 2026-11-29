#if os(iOS)
import Foundation

/// How the app and its notification extension take turns with the engine's database: two engines
/// working on it at once could both receive the same messages. Two file locks in the App Group
/// decide it, and the kernel frees them when a process ends, so nothing goes stale:
/// - `database` is held by whichever side has the database open, from before it opens it until
///   after it closes it.
/// - `app` is held by the app from asking for its engine until the engine is suspended. The
///   extension doesn't start while it is held, and stops at its next step when it gets held.
///
/// The app takes `app`, then `database` (waiting for an extension to finish its step), and lets go
/// in the reverse order. Neither may be held while iOS suspends the process, which ends a process
/// that suspends holding a lock in a shared container; so a store that couldn't be closed keeps
/// both, and iOS ending the app frees them safely.
nonisolated enum EngineHandoff {
    static let database = HandoffLock(SharedContainer.engine.appending(path: "database.lock"))
    static let app = HandoffLock(SharedContainer.engine.appending(path: "app.lock"))

    private static var defaults: UserDefaults? { SharedContainer.defaults }
    private static let onScreenKey = "engine.app.onScreen"

    // MARK: App

    /// Waits for the database, taking `app` first so a running extension stops at its next step.
    /// A lock file that can't be opened can't be opened by the extension either, which then
    /// leaves the database alone, so the app goes ahead.
    static func claimForApp() async {
        _ = await app.lock()
        _ = await database.lock()
    }

    static func releaseForApp() {
        database.unlock()
        app.unlock()
    }

    /// Whether Hivee is on screen and active, so a push gets nothing from waiting for its engine.
    /// Only read while the app holds `app`, so a value left by an app that has ended doesn't count.
    static func setAppOnScreen(_ onScreen: Bool) {
        defaults?.set(onScreen, forKey: onScreenKey)
    }

    // MARK: Extension

    /// The app has its engine, or is about to.
    static var appWantsEngine: Bool { app.isHeldElsewhere }

    static var appIsOnScreen: Bool { appWantsEngine && defaults?.bool(forKey: onScreenKey) == true }

    /// Posted by the extension when it finds the app's engine running while a push waits. An app
    /// that is only in the background to finish transfers suspends its engine at once; one on
    /// screen ignores it.
    static let extensionWaitingName = "com.midnightcat.hivee.extension-waiting" as CFString

    static func notifyExtensionWaiting() {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(extensionWaitingName), nil, nil, true)
    }
}
#endif
