import XCTest
@testable import ChatRoomCore

final class MessageGroupsTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)

    private func item(_ id: Int64, outgoing: Bool = false, at seconds: Double = 0, kind: String = "photo",
                      live: Bool = true) -> ChatMessage {
        let media: FileAttachment.Media? = switch kind {
        case "photo": .init(kind: .photo, preview: Data(), aspectRatio: 1)
        case "video": .init(kind: .video, preview: Data(), aspectRatio: 1, duration: 3)
        default: nil
        }
        let file: FileAttachment? = kind == "text" ? nil : FileAttachment(
            name: "f\(id)", size: 10, state: .ready, media: media,
            voice: kind == "voice" ? .init(duration: 2) : nil)
        var message = ChatMessage.stored(itemID: id, isOutgoing: outgoing, text: "m\(id)", date: t0.addingTimeInterval(seconds),
                                         file: file)
        message.arrivedLive = live
        return message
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

    // MARK: Holding arrivals

    private let now = Date(timeIntervalSince1970: 5_000)

    func testOpeningHoldsNothing() {
        var hold = ArrivalHold()
        let list = [item(1), item(2)]
        XCTAssertEqual(hold.visible(list, isLive: false, now: now).count, 2)
        XCTAssertFalse(hold.isHolding)
    }

    func testAPickArrivingOneByOneIsHeldUntilQuiet() {
        var hold = ArrivalHold()
        var list = [item(1, kind: "text", live: false)]
        XCTAssertEqual(hold.visible(list, isLive: false, now: now).count, 1)
        list.append(item(2))
        XCTAssertEqual(hold.visible(list, isLive: true, now: now).count, 1)
        list.append(item(3))
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(0.06)).count, 1)
        XCTAssertEqual(hold.deadline?.timeIntervalSince(now) ?? 0, 0.36, accuracy: 0.0001)
        // Still quiet for less than the quiet period after the last one.
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(0.3)).count, 1)
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(0.36)).count, 3)
        XCTAssertFalse(hold.isHolding)
    }

    func testHeldForAtMostASecond() {
        var hold = ArrivalHold()
        var list: [ChatMessage] = []
        for step in 0..<4 {
            list.append(item(Int64(step + 1)))
            _ = hold.visible(list, isLive: true, now: now.addingTimeInterval(Double(step) * 0.25))
        }
        XCTAssertEqual(hold.deadline?.timeIntervalSince(now) ?? 0, 1, accuracy: 0.0001)
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(1)).count, 4)
    }

    func testSomethingElseLetsHeldItemsThroughAtOnce() {
        var hold = ArrivalHold()
        var list = [item(1)]
        XCTAssertTrue(hold.visible(list, isLive: true, now: now).isEmpty)
        list.append(item(2, kind: "text"))
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(0.05)).compactMap(\.itemID), [1, 2])
    }

    func testADifferentKindStartsItsOwnHold() {
        var hold = ArrivalHold()
        var list = [item(1)]
        _ = hold.visible(list, isLive: true, now: now)
        list.append(item(2, kind: "file"))
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(0.05)).compactMap(\.itemID), [1])
        XCTAssertEqual(hold.held, ["item-2"])
    }

    func testOwnMessagesAndHistoryAreNeverHeld() {
        var hold = ArrivalHold()
        let list = [item(1, outgoing: true), item(2, live: false)]
        XCTAssertEqual(hold.visible(list, isLive: true, now: now).count, 2)
    }

    func testAMessageLetThroughIsNeverHeldAgain() {
        var hold = ArrivalHold()
        let list = [item(1)]
        _ = hold.visible(list, isLive: true, now: now)
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(1)).count, 1)
        XCTAssertEqual(hold.visible(list, isLive: true, now: now.addingTimeInterval(1.1)).count, 1)
    }
}
