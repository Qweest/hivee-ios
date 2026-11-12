import XCTest
@testable import HiveeEngineWire

final class EngineWireTests: XCTestCase {
    func testNoActiveUserIsSuccessfulInitializationResult() throws {
        let data = Data(#"{"error":{"error":{"errorType":{"noActiveUser":{}}}}}"#.utf8)
        let reply = try EngineWire.decode(data)
        XCTAssertEqual(reply.name, "noActiveUser")
        XCTAssertNil(try reply.activeProfile())
    }

    func testMinimalProfileDecoding() throws {
        let data = Data(#"{"result":{"activeUser":{"user":{"userId":7,"profile":{"displayName":"Quiet Otter","fullName":""}}}}}"#.utf8)
        let profile = try EngineWire.decode(data).activeProfile()
        XCTAssertEqual(profile, EngineProfile(userID: 7, displayName: "Quiet Otter"))
    }

    func testUnknownEventsRemainAvailableAndMalformedProfilesFail() throws {
        let reply = try EngineWire.decode(Data(#"{"result":{"_owsf":true,"futureEvent":{"value":42}}}"#.utf8))
        XCTAssertEqual(reply.name, "futureEvent")
        XCTAssertThrowsError(try reply.activeProfile())
        XCTAssertThrowsError(try EngineWire.decode(Data(#"{"result":{"activeUser":{"user":{}}}}"#.utf8)).activeProfile())
    }

    func testRejectedAndInvalidResponsesDoNotBecomeSuccess() {
        XCTAssertThrowsError(try EngineWire.decode(Data(#"{"error":{"error":{"errorType":{"chatNotStarted":{}}}}}"#.utf8)))
        XCTAssertThrowsError(try EngineWire.decode(Data("not json".utf8)))
        XCTAssertThrowsError(try EngineWire.decode(Data("[]".utf8)))
    }

    func testMigrationFailuresAreNotSilentlyAccepted() throws {
        try EngineWire.validateMigration(Data(#"{"ok":{}}"#.utf8))
        XCTAssertThrowsError(try EngineWire.validateMigration(Data(#"{"errorNotADatabase":{"dbFile":"chat"}}"#.utf8)))
    }

    func testPathsAreJSONEncodedRatherThanInterpolated() throws {
        let path = "/a folder/\"quoted\""
        let command = try EngineWire.filePathsCommand(files: path, temporary: "/tmp", assets: "/assets")
        XCTAssertTrue(command.hasPrefix("/set file paths "))
        let payload = Data(command.dropFirst("/set file paths ".count).utf8)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: payload) as? [String: String])
        XCTAssertEqual(object["appFilesFolder"], path)
    }

    func testProfileCommandUsesCurrentTimestamps() throws {
        let profile = try EngineWire.createProfileCommand(nickname: "Hivee123")
        XCTAssertTrue(profile.hasPrefix("/_create user "))
        XCTAssertTrue(profile.contains("\"displayName\":\"Hivee123\""))
        XCTAssertFalse(profile.contains("pastTimestamp\":true"))
    }
}
