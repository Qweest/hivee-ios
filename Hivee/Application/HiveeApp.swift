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
        _conversations = StateObject(wrappedValue: ConversationService(runtime: runtime, rooms: rooms))
        pushRegistration = PushRegistration(runtime: runtime)
        AppDelegate.pushRegistration = pushRegistration
        notifications = AppNotifications(store: rooms.chatRooms)
        AppDelegate.notifications = notifications
    }
    @Environment(\.scenePhase) private var scenePhase
#endif
    var body: some Scene {
        WindowGroup {
#if os(iOS)
            AppRootView(rooms: rooms, conversations: conversations)
                .task {
                    guard ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" else { return }
                    engine.setActive(true)
                    pushRegistration.start()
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
#else
            Text("Hivee UI is currently available on iOS.")
#endif
        }
    }
}
