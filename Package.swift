// swift-tools-version: 5.9
import PackageDescription

let package = Package(name: "HiveeUITests", platforms: [.macOS(.v13)], targets: [
    .target(name: "RoomBubbleGeometry", path: "Hivee/Features/Home",
            exclude: ["Components", "Scrolling", "HomeView.swift", "Models/RoomBubbleStore.swift", "Support/BubbleAppearance.swift"],
            sources: ["Models/Room.swift", "Models/RoomFixtures.swift", "Models/RoomNameGenerator.swift", "Layout/HoneycombLayout.swift", "Support/BubbleMetrics.swift"]),
    .testTarget(name: "HomeGeometryTests", dependencies: ["RoomBubbleGeometry"], path: "Tests/HomeGeometryTests"),
    .target(name: "HiveeEngineWire", path: "Hivee/Engine/Bridge", exclude: ["EngineBridge.h", "EngineBridge.c"]),
    .testTarget(name: "EngineWireTests", dependencies: ["HiveeEngineWire"], path: "Tests/EngineWireTests")
])
