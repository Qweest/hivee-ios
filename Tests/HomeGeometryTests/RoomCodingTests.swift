import Foundation
import XCTest
@testable import RoomBubbleGeometry

final class RoomCodingTests: XCTestCase {
    func testARoomSavedWithoutTheBackgroundSettingKeepsItsEmoji() throws {
        let json = #"{"id":"4264D997-1DA5-4053-973F-2889159EC9E3","createdAt":0,"name":"Velvet Gateway","emoji":"🌼","paletteIndex":3}"#
        let room = try JSONDecoder().decode(Room.self, from: Data(json.utf8))
        XCTAssertTrue(room.showsBackgroundEmoji)
        XCTAssertFalse(room.showsSolidOverlay)
        XCTAssertEqual(room.paletteIndex, 3)
    }

    func testTheBackgroundSettingSurvivesSaving() throws {
        let room = Room.fixtures(count: 1)[0].edited(showsBackgroundEmoji: false, showsSolidOverlay: true)
        let decoded = try JSONDecoder().decode(Room.self, from: JSONEncoder().encode(room))
        XCTAssertEqual(decoded, room)
        XCTAssertTrue(Room.random().showsBackgroundEmoji)
        XCTAssertFalse(Room.random().showsSolidOverlay)
    }
}
