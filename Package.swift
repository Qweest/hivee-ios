// swift-tools-version: 5.9
import PackageDescription

let package = Package(name: "HiveeUITests", platforms: [.macOS(.v13)], targets: [
    .target(name: "RoomBubbleGeometry", path: "Hivee/Features/Home",
            exclude: ["Components", "Scrolling", "HomeView.swift", "Models/RoomBubbleStore.swift", "Support/BubbleAppearance.swift"],
            sources: ["Models/Room.swift", "Models/RoomFixtures.swift", "Models/EmojiCatalog.swift", "Models/EmojiCatalog+Rooms.swift", "Models/EmojiCatalog+Picker.swift", "Models/RoomNameGenerator.swift", "Layout/HoneycombLayout.swift", "Support/BubbleMetrics.swift"]),
    .testTarget(name: "HomeGeometryTests", dependencies: ["RoomBubbleGeometry"], path: "Tests/HomeGeometryTests"),
    .target(name: "ChatRoomCore", path: "Hivee/Features/ChatRoom",
            exclude: ["ChatRoomView.swift", "Components"],
            sources: ["Layout/EmojiScatter.swift", "Support/QRCodeImage.swift", "Support/VoiceCapture.swift", "Models/Conversation.swift", "Models/MessageGroups.swift", "Models/MessageDay.swift", "Models/EmojiOnly.swift", "Models/MessageLinks.swift", "Models/LinkPreviewPage.swift"]),
    .testTarget(name: "ChatRoomTests", dependencies: ["ChatRoomCore"], path: "Tests/ChatRoomTests"),
    .target(name: "HiveeEngineWire", path: "Hivee/Engine/Bridge", exclude: ["EngineBridge.h", "EngineBridge.c"]),
    .testTarget(name: "EngineWireTests", dependencies: ["HiveeEngineWire"], path: "Tests/EngineWireTests"),
    .target(name: "HiveeEngineRuntime", path: "Hivee/Engine/Runtime", sources: ["HandoffLock.swift"]),
    .testTarget(name: "EngineRuntimeTests", dependencies: ["HiveeEngineRuntime"], path: "Tests/EngineRuntimeTests")
])
