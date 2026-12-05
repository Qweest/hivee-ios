import XCTest
@testable import ChatRoomCore

final class MessageGroupsTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)

    private func item(_ id: Int64, outgoing: Bool = false, at seconds: Double = 0, kind: String = "photo") -> ChatMessage {
        let media: FileAttachment.Media? = switch kind {
        case "photo": .init(kind: .photo, preview: Data(), aspectRatio: 1)
        case "video": .init(kind: .video, preview: Data(), aspectRatio: 1, duration: 3)
        default: nil
        }
        let file: FileAttachment? = kind == "text" ? nil : FileAttachment(
            name: "f\(id)", size: 10, state: .ready, media: media,
            voice: kind == "voice" ? .init(duration: 2) : nil)
        return ChatMessage.stored(itemID: id, isOutgoing: outgoing, text: "m\(id)", date: t0.addingTimeInterval(seconds),
                                  file: file)
    }

    private func ids(_ groups: [[ChatMessage]]) -> [[Int64]] { groups.map { $0.compactMap(\.itemID) } }

    // MARK: Grouping

    func testOnePickGroupsPhotosAndVideosTogether() {
        let list = [item(1), item(2, kind: "video"), item(3, at: 1)]
        XCTAssertEqual(ids(MessageGroups.group(list)), [[1, 2, 3]])
    }

    func testFilesGroupApartFromMedia() {
        let list = [item(1), item(2), item(3, kind: "file"), item(4, kind: "file")]
        XCTAssertEqual(ids(MessageGroups.group(list)), [[1, 2], [3, 4]])
    }

    func testTextVoiceAndTheOtherSenderEndAGroup() {
        let list = [item(1), item(2, kind: "text"), item(3), item(4, kind: "voice"), item(5, kind: "voice"),
                    item(6), item(7, outgoing: true)]
        XCTAssertEqual(ids(MessageGroups.group(list)), [[1], [2], [3], [4], [5], [6], [7]])
    }

    func testItemsSentMoreThanASecondApartStayApart() {
        let list = [item(1), item(2, at: 0.9), item(3, at: 1.5)]
        XCTAssertEqual(ids(MessageGroups.group(list)), [[1, 2], [3]])
    }

    func testLeftToRightReversesOnlyTheUsersOwnStacks() {
        let list = [item(1, kind: "text"), item(2), item(3), item(4, outgoing: true, at: 5), item(5, outgoing: true, at: 5),
                    item(6, outgoing: true, at: 5), item(7, at: 9, kind: "text")]
        XCTAssertEqual(MessageGroups.leftToRight(list).compactMap(\.itemID), [1, 2, 3, 6, 5, 4, 7])
    }
}
