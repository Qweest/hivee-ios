import SwiftUI

@main
struct HiveeApp: App {
#if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var engine: EngineRuntime
    @StateObject private var rooms: RoomService
    @StateObject private var conversations: ConversationService
    @State private var backgroundTransfers = BackgroundTransfers()
    private let pushRegistration: PushRegistration
    private let notifications: AppNotifications

    init() {
        let runtime = EngineRuntime()
        let rooms = RoomService(runtime: runtime)
        _engine = StateObject(wrappedValue: runtime)
        _rooms = StateObject(wrappedValue: rooms)
        let conversations = ConversationService(runtime: runtime, rooms: rooms)
        _conversations = StateObject(wrappedValue: conversations)
        pushRegistration = PushRegistration(runtime: runtime)
        AppDelegate.pushRegistration = pushRegistration
        let notifications = AppNotifications(store: rooms.chatRooms)
        self.notifications = notifications
        AppDelegate.notifications = notifications
        conversations.onMessagesDeleted = { notifications.removeNotifications(forMessages: $0) }
    }
    @Environment(\.scenePhase) private var scenePhase

    /// Debug builds launched with `-demo YES` run the real screens on `DemoHomePreview`'s made-up
    /// rooms and partner instead of the engine, so UI tests are fast and give the same result every
    /// run. The engine never starts, nothing is saved, and no notification permission is asked.
    private static var isDemo: Bool {
#if DEBUG
        UserDefaults.standard.bool(forKey: "demo")
#else
        false
#endif
    }
#endif
    var body: some Scene {
        WindowGroup {
#if os(iOS)
            if Self.isDemo {
#if DEBUG
                DemoHomePreview()
#endif
            } else {
                appRoot
            }
#else
            Text("Hivee UI is currently available on iOS.")
#endif
        }
    }

#if os(iOS)
    private var appRoot: some View {
        AppRootView(rooms: rooms, conversations: conversations)
            .task {
                guard ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" else { return }
                engine.setActive(true)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    backgroundTransfers.appWillEnterForeground()
                    engine.setActive(true)
                } else if phase == .background {
                    rooms.saveNow()
                    // Uploads and downloads in progress finish first, within the time iOS gives.
                    backgroundTransfers.appDidEnterBackground(runtime: engine, pending: conversations.$hasPendingTransfers)
                }
            }
    }
#endif
}
