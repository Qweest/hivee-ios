import XCTest
@testable import HiveeEngineWire

final class MessageWireTests: XCTestCase {
    private func reply(_ name: String, _ json: String) -> EngineReply {
        EngineReply(name: name, payload: Data(json.utf8))
    }

    private func item(id: Int, direction: String = "sndMsgContent", text: String = "Hi",
                      status: String = #"{"sndNew":{}}"#, deleted: String = "null") -> String {
        #"{"meta":{"itemId":\#(id),"itemTs":"2026-11-13T10:00:00.123Z","itemStatus":\#(status),"itemDeleted":\#(deleted)},"#
            + #""content":{"\#(direction)":{"msgContent":{"type":"text","text":"\#(text)"}}}}"#
    }

    private func wrapped(_ item: String, contactID: Int = 9) -> String {
        #"{"chatInfo":{"direct":{"contact":{"contactId":\#(contactID)}}},"chatItem":\#(item)}"#
    }

    func testCommands() throws {
        XCTAssertEqual(try MessageWire.sendCommand(contactID: 9, text: "Hi \"there\""),
                       #"/_send @9 json [{"mentions":{},"msgContent":{"text":"Hi \"there\"","type":"text"}}]"#)
        XCTAssertEqual(MessageWire.historyCommand(contactID: 9, count: 200), "/_get chat @9 count=200")
        XCTAssertEqual(MessageWire.deleteCommand(contactID: 9, itemIDs: [3, 4]), "/_delete item @9 3,4 internal")
        XCTAssertEqual(MessageWire.clearCommand(contactID: 9), "/_clear chat @9")
    }

    func testClearingIsConfirmedByChatCleared() {
        XCTAssertNoThrow(try MessageWire.validateClearing(reply("chatCleared", "{}")))
        XCTAssertThrowsError(try MessageWire.validateClearing(reply("chatCmdError", "{}")))
    }

    func testSentReplyGivesTheStoredMessage() throws {
        let sent = try MessageWire.sent(reply("newChatItems", #"{"user":{"userId":1},"chatItems":["# + wrapped(item(id: 5)) + "]}"))
        XCTAssertEqual(sent.itemID, 5)
        XCTAssertEqual(sent.contactID, 9)
        XCTAssertTrue(sent.isOutgoing)
        XCTAssertEqual(sent.text, "Hi")
        XCTAssertFalse(sent.isFailed)
        XCTAssertEqual(sent.date.timeIntervalSince1970, 1_794_564_000.123, accuracy: 0.001)
        XCTAssertThrowsError(try MessageWire.sent(reply("chatCmdError", "{}")))
    }

    func testHistoryKeepsTextMessagesInOrder() throws {
        let other = #"{"meta":{"itemId":3,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"content":{"rcvDirectEvent":{}}}"#
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
            + [item(id: 1), item(id: 2, direction: "rcvMsgContent", status: #"{"rcvNew":{}}"#), other,
               item(id: 4, deleted: #"{"deleted":{}}"#)].joined(separator: ",") + "]}}"))
        XCTAssertEqual(history.map(\.itemID), [1, 2])
        XCTAssertEqual(history.map(\.isOutgoing), [true, false])
        XCTAssertNil(history[0].contactID)
    }

    func testEachMessageCarriesWhetherItIsStillUnread() throws {
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
            + [item(id: 1, direction: "rcvMsgContent", status: #"{"rcvNew":{}}"#),
               item(id: 2, direction: "rcvMsgContent", status: #"{"rcvRead":{}}"#),
               item(id: 3, direction: "rcvMsgContent", status: #"{"type":"rcvNew"}"#),
               item(id: 4)].joined(separator: ",") + "]}}"))
        // An older message left unread is unread, however many newer ones were read.
        XCTAssertEqual(history.map(\.isUnread), [true, false, true, false])
    }

    func testFailuresAndWarnings() throws {
        func status(_ json: String) throws -> Bool {
            try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["# + item(id: 1, status: json) + "]}}"))[0].isFailed
        }
        XCTAssertTrue(try status(#"{"sndError":{"agentError":"auth"}}"#))
        XCTAssertTrue(try status(#"{"sndErrorAuth":{}}"#))
        // The engine keeps retrying after a warning.
        XCTAssertFalse(try status(#"{"sndWarning":{"agentError":"quota"}}"#))
        XCTAssertFalse(try status(#"{"type":"sndSent","sndProgress":"complete"}"#))
    }

    func testEventsAreFilteredByProfile() {
        let body = #"{"user":{"userId":1},"chatItems":["# + wrapped(item(id: 7, direction: "rcvMsgContent")) + "]}"
        XCTAssertEqual(MessageWire.messages(in: reply("newChatItems", body), userID: 1).map(\.itemID), [7])
        XCTAssertTrue(MessageWire.messages(in: reply("newChatItems", body), userID: 2).isEmpty)
        XCTAssertTrue(MessageWire.messages(in: reply("contactConnected", body), userID: 1).isEmpty)
        let updated = #"{"user":{"userId":1},"chatItem":"# + wrapped(item(id: 7)) + "}"
        XCTAssertEqual(MessageWire.messages(in: reply("chatItemUpdated", updated), userID: 1).map(\.itemID), [7])
    }

    func testDeletion() {
        XCTAssertNoThrow(try MessageWire.validateDeletion(reply("chatItemsDeleted", "{}")))
        XCTAssertThrowsError(try MessageWire.validateDeletion(reply("chatCmdError", "{}")))
    }

    func testUnreadCountsAndReadCommand() throws {
        let chats = reply("apiChats", #"""
        {"chats":[{"chatInfo":{"direct":{"contact":{"contactId":9}}},"chatStats":{"unreadCount":3,"minUnreadItemId":1}},
                  {"chatInfo":{"direct":{"contact":{"contactId":10}}},"chatStats":{"unreadCount":0}},
                  {"chatInfo":{"contactConnection":{"contactConnection":{"pccConnId":8}}},"chatStats":{"unreadCount":0}}]}
        """#)
        XCTAssertEqual(try MessageWire.unreadCounts(inChats: chats), [9: 3])
        XCTAssertThrowsError(try MessageWire.unreadCounts(inChats: reply("apiChat", "{}")))
        XCTAssertEqual(MessageWire.readCommand(contactID: 9, itemIDs: [4, 5]), "/_read chat items @9 4,5")
        XCTAssertNoThrow(try MessageWire.validateRead(reply("itemsReadForChat", "{}")))
        XCTAssertThrowsError(try MessageWire.validateRead(reply("chatCmdError", "{}")))
    }

    func testHiddenUnreadItems() {
        let rcvNew = #"{"rcvNew":{}}"#
        let undecryptable = #"{"meta":{"itemId":3,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
            + #""content":{"rcvDecryptionError":{}}}"#
        let readEvent = #"{"meta":{"itemId":6,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvRead":{}}},"#
            + #""content":{"rcvDirectEvent":{}}}"#
        let items = [item(id: 1), item(id: 2, direction: "rcvMsgContent", status: rcvNew), undecryptable,
                     item(id: 4, direction: "rcvMsgContent", status: rcvNew, deleted: #"{"deleted":{}}"#),
                     item(id: 5, direction: "sndMsgContent", deleted: #"{"deleted":{}}"#), readEvent]
        let history = reply("apiChat", #"{"chat":{"chatItems":["# + items.joined(separator: ",") + "]}}")
        // Shown messages, sent items and items already read are left alone.
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: history), [3, 4])
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: reply("chatCmdError", "{}")), [])

        let event = #"{"user":{"userId":1},"chatItems":["# + [wrapped(undecryptable, contactID: 9),
            wrapped(item(id: 2, direction: "rcvMsgContent", status: rcvNew), contactID: 9),
            wrapped(item(id: 4, direction: "rcvMsgContent", status: rcvNew, deleted: #"{"deleted":{}}"#), contactID: 10)]
            .joined(separator: ",") + "]}"
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("newChatItems", event), userID: 1), [9: [3], 10: [4]])
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("newChatItems", event), userID: 2), [:])
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("contactConnected", event), userID: 1), [:])
    }

    private func fileItem(id: Int, direction: String, status: String, path: String? = nil) -> String {
        let source = path.map { #","fileSource":{"filePath":"\#($0)"}"# } ?? ""
        return #"{"meta":{"itemId":\#(id),"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"sndNew":{}}},"#
            + #""content":{"\#(direction)":{"msgContent":{"type":"file","text":""}}},"#
            + #""file":{"fileId":\#(id + 100),"fileName":"plan.pdf","fileSize":2400,"fileStatus":\#(status)\#(source)}}"#
    }

    func testFileMessagesAndStatuses() throws {
        let cases: [(String, String, EngineFile.Status, Bool)] = [
            ("sndMsgContent", #"{"sndStored":{}}"#, .uploading, false),
            ("sndMsgContent", #"{"sndTransfer":{"sndProgress":1,"sndTotal":2}}"#, .uploading, false),
            ("sndMsgContent", #"{"sndComplete":{}}"#, .uploaded, false),
            ("sndMsgContent", #"{"sndError":{"sndFileError":{"other":{"fileError":"x"}}}}"#, .uploadFailed, true),
            ("rcvMsgContent", #"{"rcvInvitation":{}}"#, .offered, false),
            ("rcvMsgContent", #"{"rcvAccepted":{}}"#, .downloading, false),
            ("rcvMsgContent", #"{"rcvTransfer":{"rcvProgress":1,"rcvTotal":2}}"#, .downloading, false),
            ("rcvMsgContent", #"{"rcvComplete":{}}"#, .downloaded, false),
            ("rcvMsgContent", #"{"rcvCancelled":{}}"#, .unavailable, false),
        ]
        for (index, (direction, status, expected, failed)) in cases.enumerated() {
            let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
                + fileItem(id: index, direction: direction, status: status, path: "plan.pdf") + "]}}"))
            XCTAssertEqual(history.first?.file?.status, expected, status)
            XCTAssertEqual(history.first?.isFailed, failed, status)
            XCTAssertEqual(history.first?.file?.name, "plan.pdf")
            XCTAssertEqual(history.first?.file?.size, 2400)
            XCTAssertEqual(history.first?.file?.path, "plan.pdf")
        }
        // A file message without its file part, and other kinds of message, are not shown.
        let bare = #"{"meta":{"itemId":9,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
            + #""content":{"rcvMsgContent":{"msgContent":{"type":"file","text":""}}}}"#
        let image = #"{"meta":{"itemId":10,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
            + #""content":{"rcvMsgContent":{"msgContent":{"type":"image","text":"","image":"data:"}}}}"#
        let hidden = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["# + bare + "," + image + "]}}"))
        XCTAssertTrue(hidden.isEmpty)
        // Shown files are no longer hidden unread items.
        let offered = reply("apiChat", #"{"chat":{"chatItems":["#
            + fileItem(id: 1, direction: "rcvMsgContent", status: #"{"rcvInvitation":{}}"#).replacingOccurrences(of: "sndNew", with: "rcvNew") + "]}}")
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: offered), [])
    }

    func testFileCommandsAndReplies() throws {
        XCTAssertEqual(try MessageWire.sendFilesCommand(contactID: 9, paths: ["a.pdf", "b 1.txt"]),
                       #"/_send @9 json [{"fileSource":{"filePath":"a.pdf"},"mentions":{},"msgContent":{"text":"","type":"file"}},"#
                       + #"{"fileSource":{"filePath":"b 1.txt"},"mentions":{},"msgContent":{"text":"","type":"file"}}]"#)
        XCTAssertEqual(MessageWire.receiveFileCommand(fileID: 7), "/freceive 7 approved_relays=on encrypt=off")
        let sent = try MessageWire.sentMessages(reply("newChatItems", #"{"user":{"userId":1},"chatItems":["#
            + wrapped(fileItem(id: 1, direction: "sndMsgContent", status: #"{"sndStored":{}}"#)) + ","
            + wrapped(fileItem(id: 2, direction: "sndMsgContent", status: #"{"sndStored":{}}"#)) + "]}"))
        XCTAssertEqual(sent.map(\.itemID), [1, 2])
        XCTAssertEqual(sent.map(\.file?.fileID), [101, 102])
        XCTAssertThrowsError(try MessageWire.sentMessages(reply("chatCmdError", "{}")))
        let accepted = try MessageWire.receivedFile(reply("rcvFileAccepted", #"{"user":{"userId":1},"chatItem":"#
            + wrapped(fileItem(id: 3, direction: "rcvMsgContent", status: #"{"rcvAccepted":{}}"#)) + "}"))
        XCTAssertEqual(accepted.file?.status, .downloading)
        XCTAssertThrowsError(try MessageWire.receivedFile(reply("chatCmdError", "{}")))
    }

    func testFileEventsCarryTheirMessage() {
        // Progress events wrap the message as chatItem or chatItem_.
        let complete = #"{"user":{"userId":1},"chatItem":"#
            + wrapped(fileItem(id: 4, direction: "sndMsgContent", status: #"{"sndComplete":{}}"#)) + "}"
        XCTAssertEqual(MessageWire.messages(in: reply("sndFileCompleteXFTP", complete), userID: 1).first?.file?.status, .uploaded)
        let error = #"{"user":{"userId":1},"chatItem_":"#
            + wrapped(fileItem(id: 5, direction: "rcvMsgContent", status: #"{"rcvError":{"rcvFileError":{"other":{"fileError":"x"}}}}"#)) + "}"
        XCTAssertEqual(MessageWire.messages(in: reply("rcvFileError", error), userID: 1).first?.file?.status, .unavailable)
        let done = #"{"user":{"userId":1},"chatItem":"#
            + wrapped(fileItem(id: 6, direction: "rcvMsgContent", status: #"{"rcvComplete":{}}"#)) + "}"
        XCTAssertEqual(MessageWire.messages(in: reply("rcvFileComplete", done), userID: 1).first?.file?.status, .downloaded)
    }

    func testPhotoMessages() throws {
        let preview = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])
        XCTAssertEqual(try MessageWire.sendPhotosCommand(contactID: 9, photos: [(path: "F/IMG.jpg", preview: preview)]),
                       #"/_send @9 json [{"fileSource":{"filePath":"F\/IMG.jpg"},"mentions":{},"#
                       + #""msgContent":{"image":"data:image\/jpg;base64,"#
                       + preview.base64EncodedString().replacingOccurrences(of: "/", with: #"\/"#)
                       + #"","text":"","type":"image"}}]"#)
        func photo(_ image: String) -> String {
            #"{"meta":{"itemId":1,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
                + #""content":{"rcvMsgContent":{"msgContent":{"type":"image","text":"","image":"\#(image)"}}},"#
                + #""file":{"fileId":101,"fileName":"IMG.jpg","fileSize":57000,"fileStatus":{"rcvInvitation":{}}}}"#
        }
        // The preview's data URI is decoded, whatever image type it names; JSON may escape its slashes.
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
            + photo(#"data:image\/png;base64,"# + preview.base64EncodedString()) + "]}}"))
        XCTAssertEqual(history.first?.media, EngineMedia(kind: .photo, preview: preview))
        XCTAssertEqual(history.first?.file?.status, .offered)
        XCTAssertEqual(history.first?.file?.size, 57000)
        // A photo without a readable preview is not shown, so it stays a hidden unread item.
        let broken = reply("apiChat", #"{"chat":{"chatItems":["# + photo("not a data uri") + "]}}")
        XCTAssertEqual(try MessageWire.history(broken), [])
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: broken), [1])
        // A shown photo is no longer a hidden unread item.
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: reply("apiChat", #"{"chat":{"chatItems":["#
            + photo(MessageWire.previewPrefix + preview.base64EncodedString()) + "]}}")), [])
    }

    func testLinkMessages() throws {
        let image = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])
        XCTAssertEqual(try MessageWire.sendLinkCommand(contactID: 9, text: "See https://example.com/a", address: "https://example.com/a",
                                                       title: "A \"page\"", image: image),
                       #"/_send @9 json [{"mentions":{},"msgContent":{"preview":{"description":"","image":"data:image\/jpg;base64,"#
                       + image.base64EncodedString().replacingOccurrences(of: "/", with: #"\/"#) + #"","title":"A \"page\"","uri":"https:\/\/example.com\/a"},"#
                       + #""text":"See https:\/\/example.com\/a","type":"link"}}]"#)
        // Without a picture the field is still there, empty.
        XCTAssertTrue(try MessageWire.sendLinkCommand(contactID: 9, text: "x", address: "https://example.com", title: "T", image: nil)
            .contains(#""image":"","title":"T""#))
        func link(_ preview: String) -> String {
            #"{"meta":{"itemId":1,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
                + #""content":{"rcvMsgContent":{"msgContent":{"type":"link","text":"See https:\/\/example.com\/a"\#(preview)}}}}"#
        }
        func history(_ preview: String) throws -> [EngineMessage] {
            try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["# + link(preview) + "]}}"))
        }
        // The text is the message; the preview comes along, its picture decoded from the data URI.
        let full = try history(#","preview":{"uri":"https:\/\/example.com\/a","title":"A page","description":"About it","image":""#
            + MessageWire.previewPrefix + image.base64EncodedString() + #""}"#)
        XCTAssertEqual(full.first?.text, "See https://example.com/a")
        XCTAssertNil(full.first?.file)
        XCTAssertEqual(full.first?.linkPreview,
                       EngineLinkPreview(uri: "https://example.com/a", title: "A page", description: "About it", image: image))
        // A preview without a readable picture keeps its words.
        let plain = try history(#","preview":{"uri":"https:\/\/example.com\/a","title":"A page","description":"","image":""}"#)
        XCTAssertEqual(plain.first?.linkPreview, EngineLinkPreview(uri: "https://example.com/a", title: "A page", description: "", image: nil))
        // A link message whose preview can't be read is still shown, as its text.
        let bare = try history("")
        XCTAssertEqual(bare.map(\.text), ["See https://example.com/a"])
        XCTAssertNil(bare.first?.linkPreview)
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: reply("apiChat", #"{"chat":{"chatItems":["# + link("") + "]}}")), [])
    }

    func testVideoMessages() throws {
        let preview = Data([0xFF, 0xD8, 0xFF, 0xE0, 4, 5, 6])
        XCTAssertEqual(try MessageWire.sendVideosCommand(contactID: 9, videos: [(path: "F/VID.mp4", preview: preview, duration: 42)]),
                       #"/_send @9 json [{"fileSource":{"filePath":"F\/VID.mp4"},"mentions":{},"#
                       + #""msgContent":{"duration":42,"image":"data:image\/jpg;base64,"#
                       + preview.base64EncodedString().replacingOccurrences(of: "/", with: #"\/"#)
                       + #"","text":"","type":"video"}}]"#)
        func video(_ content: String) -> String {
            #"{"meta":{"itemId":1,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
                + #""content":{"rcvMsgContent":{"msgContent":{"type":"video","text":""\#(content)}}},"#
                + #""file":{"fileId":102,"fileName":"VID.mp4","fileSize":6400000,"fileStatus":{"rcvInvitation":{}}}}"#
        }
        let image = #","image":"data:image\/jpg;base64,"# + preview.base64EncodedString() + #"""#
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
            + video(image + #","duration":42"#) + "]}}"))
        XCTAssertEqual(history.first?.media, EngineMedia(kind: .video, preview: preview, duration: 42))
        XCTAssertEqual(history.first?.file?.size, 6_400_000)
        // A video without its length is not shown, so it stays a hidden unread item.
        let broken = reply("apiChat", #"{"chat":{"chatItems":["# + video(image) + "]}}")
        XCTAssertEqual(try MessageWire.history(broken), [])
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: broken), [1])
    }

    func testVoiceMessages() throws {
        XCTAssertEqual(try MessageWire.sendVoiceCommand(contactID: 9, path: "F/voice_1.m4a", duration: 12),
                       #"/_send @9 json [{"fileSource":{"filePath":"F\/voice_1.m4a"},"mentions":{},"#
                       + #""msgContent":{"duration":12,"text":"","type":"voice"}}]"#)
        func voice(_ content: String) -> String {
            #"{"meta":{"itemId":1,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
                + #""content":{"rcvMsgContent":{"msgContent":{"type":"voice","text":""\#(content)}}},"#
                + #""file":{"fileId":103,"fileName":"voice_20261113_100000.m4a","fileSize":48000,"fileStatus":{"rcvInvitation":{}}}}"#
        }
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["# + voice(#","duration":12"#) + "]}}"))
        XCTAssertEqual(history.first?.voiceDuration, 12)
        XCTAssertNil(history.first?.media)
        XCTAssertEqual(history.first?.file?.size, 48_000)
        // A voice message without its audio file (the engine always writes the length, but the file
        // comes from the other person) is not shown, so it stays a hidden unread item.
        let noFile = #"{"meta":{"itemId":2,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
            + #""content":{"rcvMsgContent":{"msgContent":{"type":"voice","text":"","duration":3}}}}"#
        let broken = reply("apiChat", #"{"chat":{"chatItems":["# + noFile + "]}}")
        XCTAssertEqual(try MessageWire.history(broken), [])
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: broken), [2])
        // The one just sent comes back with its length and its place in the files folder.
        let sentItem = #"{"meta":{"itemId":7,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"sndNew":{}}},"#
            + #""content":{"sndMsgContent":{"msgContent":{"type":"voice","text":"","duration":12}}},"#
            + #""file":{"fileId":104,"fileName":"voice_1.m4a","fileSize":48000,"fileStatus":{"sndStored":{}},"#
            + #""fileSource":{"filePath":"F/voice_1.m4a"}}}"#
        let sent = try MessageWire.sent(reply("newChatItems", #"{"user":{"userId":1},"chatItems":["# + wrapped(sentItem) + "]}"))
        XCTAssertTrue(sent.isOutgoing)
        XCTAssertEqual(sent.voiceDuration, 12)
        XCTAssertEqual(sent.file?.path, "F/voice_1.m4a")
        XCTAssertEqual(sent.file?.status, .uploading)
    }

    func testDeletionsElsewhere() {
        let event = EngineReply(name: "chatItemsDeleted", payload: Data(#"""
        {"user":{"userId":1},"byUser":false,"timed":false,"chatItemDeletions":[
          {"deletedChatItem":{"chatInfo":{"_owsf":true,"direct":{"contact":{"contactId":7}}},
                              "chatItem":{"meta":{"itemId":42,"itemStatus":{"_owsf":true,"rcvNew":{}}}}},
           "toChatItem":null},
          {"deletedChatItem":{"chatInfo":{"direct":{"contact":{"contactId":7}}},
                              "chatItem":{"meta":{"itemId":43,"itemStatus":{"rcvRead":{}}}}}}]}
        """#.utf8))
        XCTAssertEqual(MessageWire.deletions(in: event, userID: 1), [
            EngineDeletion(contactID: 7, itemID: 42, wasUnread: true),
            EngineDeletion(contactID: 7, itemID: 43, wasUnread: false),
        ])
        XCTAssertEqual(MessageWire.deletions(in: event, userID: 2), [])
        let history = EngineReply(name: "apiChat", payload: Data(#"""
        {"chat":{"chatItems":[{"meta":{"itemId":1,"itemDeleted":null}},
                              {"meta":{"itemId":2,"itemDeleted":{"_owsf":true,"deleted":{}}}}]}}
        """#.utf8))
        XCTAssertEqual(MessageWire.deletedItemIDs(inHistory: history), [2])
    }
}
