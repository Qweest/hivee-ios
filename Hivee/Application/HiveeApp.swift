import SwiftUI

@main
struct HiveeApp: App {
#if os(iOS)
    @StateObject private var engine = EngineRuntime()
    @Environment(\.scenePhase) private var scenePhase
#endif
    var body: some Scene {
        WindowGroup {
#if os(iOS)
            AppRootView()
                .task {
                    guard ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" else { return }
                    engine.setActive(true)
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { engine.setActive(true) }
                    else if phase == .background { engine.setActive(false) }
                }
#else
            Text("Hivee UI is currently available on iOS.")
#endif
        }
    }
}
