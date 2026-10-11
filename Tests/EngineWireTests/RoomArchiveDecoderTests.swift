import Foundation
import XCTest
@testable import HiveeEngineWire

final class RoomArchiveDecoderTests: XCTestCase {
    private struct Record: Codable, Equatable {
        let id: UUID
        let name: String
    }

    func testInvalidEntriesDoNotHideValidRooms() throws {
        let first = Record(id: UUID(), name: "Purple Forest")
        let last = Record(id: UUID(), name: "Quiet Room")
        let valid = try JSONEncoder().encode([first, last])
        var entries = try XCTUnwrap(JSONSerialization.jsonObject(with: valid) as? [Any])
        entries.insert(["id": "invalid", "name": "Broken"], at: 1)
        entries.append(NSNull())
        entries.append(["id": UUID().uuidString])
        let data = try JSONSerialization.data(withJSONObject: entries)
        let decoded = try RoomArchiveDecoder.decode(Record.self, from: data, identity: { $0.id })
        XCTAssertEqual(decoded, [first, last])
    }

    func testDuplicateRoomIDsKeepFirstAppearance() throws {
        let id = UUID()
        let first = Record(id: id, name: "Original")
        let data = try JSONEncoder().encode([first, Record(id: id, name: "Duplicate")])
        XCTAssertEqual(try RoomArchiveDecoder.decode(Record.self, from: data, identity: { $0.id }), [first])
    }

    func testBrokenArchiveIsRejectedRatherThanPartiallyMisinterpreted() {
        for json in ["{", "{}", "null"] {
            XCTAssertThrowsError(try RoomArchiveDecoder.decode(Record.self, from: Data(json.utf8), identity: { $0.id }))
        }
    }
}
