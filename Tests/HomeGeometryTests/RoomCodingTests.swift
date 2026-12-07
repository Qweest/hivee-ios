import Foundation
import XCTest
@testable import RoomBubbleGeometry

final class RoomCodingTests: XCTestCase {
    private static let record = #"{"id":"4264D997-1DA5-4053-973F-2889159EC9E3","createdAt":0,"name":"Velvet Gateway","emoji":"🌼","paletteIndex":3"#

    func testARoomSavedWithoutABackgroundShowsItsEmoji() throws {
        let room = try JSONDecoder().decode(Room.self, from: Data((Self.record + "}").utf8))
        XCTAssertEqual(room.background, .emoji)
        XCTAssertEqual(room.paletteIndex, 3)
    }

    func testAnUnknownBackgroundStillLoadsTheRoom() throws {
        let json = Self.record + #","background":"aurora"}"#
        let room = try JSONDecoder().decode(Room.self, from: Data(json.utf8))
        XCTAssertEqual(room.background, .emoji)
        XCTAssertEqual(room.name, "Velvet Gateway")
    }

    func testTheBackgroundSurvivesSaving() throws {
        for background in Room.Background.allCases {
            let room = Room.fixtures(count: 1)[0].edited(background: background)
            let decoded = try JSONDecoder().decode(Room.self, from: JSONEncoder().encode(room))
            XCTAssertEqual(decoded, room)
        }
        XCTAssertEqual(Room.random().background, .emoji)
    }

    func testEachBackgroundShowsItsLayers() {
        XCTAssertTrue(Room.Background.emoji.showsEmoji)
        XCTAssertFalse(Room.Background.emoji.showsOverlay)
        XCTAssertFalse(Room.Background.color.showsEmoji)
        XCTAssertFalse(Room.Background.color.showsOverlay)
        XCTAssertTrue(Room.Background.overlay.showsEmoji)
        XCTAssertTrue(Room.Background.overlay.showsOverlay)
    }
}
