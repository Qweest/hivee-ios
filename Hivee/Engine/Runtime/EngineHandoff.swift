#if os(iOS)
import Foundation

/// How the app and its notification extension take turns with the engine's database: two engines
/// working on it at once could both receive the same messages. Each side writes what it is doing to
/// the App Group's shared defaults; the extension only opens the database while the app's engine is
/// suspended and stops when the app marks itself active, and the app marks itself active first,
/// then waits for the extension to let go (up to 10 s) before activating its own.
nonisolated enum EngineHandoff {
    enum AppState: String { case active, suspending, suspended }

    /// The app rewrites `active` this often while its engine runs, so a state left behind by an app
    /// that was killed while active (swiped away right after opening) goes stale within seconds
    /// instead of locking the extension out.
    static let appRefresh: Duration = .seconds(5)
    static let appStaleAfter: TimeInterval = 15
    /// The extension has about 30 seconds per push; a busy mark older than that was left by one that died.
    private static let extensionStaleAfter: TimeInterval = 35

    private static var defaults: UserDefaults? { SharedContainer.defaults }
    private static let appStateKey = "engine.app.state"
    private static let appDateKey = "engine.app.date"
    private static let extensionDateKey = "engine.extension.busySince"

    static func setApp(_ state: AppState) {
        defaults?.set(state.rawValue, forKey: appStateKey)
        defaults?.set(Date().timeIntervalSince1970, forKey: appDateKey)
    }

    /// What the app's engine is doing; nil when the app has never written it.
    static var appState: AppState? {
        guard let raw = defaults?.string(forKey: appStateKey), let state = AppState(rawValue: raw) else { return nil }
        let written = defaults?.double(forKey: appDateKey) ?? 0
        if state != .suspended, Date().timeIntervalSince1970 - written > appStaleAfter { return .suspended }
        return state
    }

    /// Posted by the extension when it finds the app's engine running while a push waits. An app
    /// that is only in the background to finish transfers suspends its engine at once; one on
    /// screen ignores it.
    static let extensionWaitingName = "com.midnightcat.hivee.extension-waiting" as CFString

    static func notifyExtensionWaiting() {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(extensionWaitingName), nil, nil, true)
    }

    static func setExtensionBusy(_ busy: Bool) {
        if busy {
            defaults?.set(Date().timeIntervalSince1970, forKey: extensionDateKey)
        } else {
            defaults?.removeObject(forKey: extensionDateKey)
        }
    }

    static var extensionBusy: Bool {
        guard let since = defaults?.object(forKey: extensionDateKey) as? Double else { return false }
        return Date().timeIntervalSince1970 - since < extensionStaleAfter
    }
}
#endif
