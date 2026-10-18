// swift-tools-version: 5.9
import PackageDescription

let package = Package(name: "HiveeUITests", platforms: [.macOS(.v13)], targets: [
    .target(name: "RoomBubbleGeometry", path: "Hivee/Features/Home",
            exclude: ["Components", "Scrolling", "HomeView.swift", "Models/RoomBubbleStore.swift", "Support/BubbleAppearance.swift"],
            sources: ["Models/Room.swift", "Models/RoomFixtures.swift", "Models/RoomNameGenerator.swift", "Layout/HoneycombLayout.swift", "Support/BubbleMetrics.swift"]),
    .testTarget(name: "HomeGeometryTests", dependencies: ["RoomBubbleGeometry"], path: "Tests/HomeGeometryTests"),
    .target(name: "HiveeConversation", path: "Hivee",
            exclude: ["Engine", "Application", "Assets.xcassets", "Resources", "Features/Home", "Features/Chat/Components", "Features/Chat/ChatView.swift", "Features/Chat/Models/InvitationPresentation.swift", "Shared/Components"],
            sources: ["Features/Chat/Models/ChatMessage.swift", "Features/Chat/Models/ChatMessageFixtures.swift", "Features/Chat/Models/Conversation.swift", "Features/Chat/Models/MessageScrollUpdate.swift", "Shared/Support/DemoConversationFactory.swift"]),
    .testTarget(name: "ConversationTests", dependencies: ["HiveeConversation"], path: "Tests/ConversationTests"),
    .target(name: "HiveeEngineWire", path: "Hivee/Engine/Bridge", exclude: ["EngineBridge.h", "EngineBridge.c"]),
    .testTarget(name: "EngineWireTests", dependencies: ["HiveeEngineWire"], path: "Tests/EngineWireTests")
])
