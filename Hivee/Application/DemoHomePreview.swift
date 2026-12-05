#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or
/// persistence: invite links are made up after a short delay (or fail when asked to), a made-up
/// partner joins a few seconds after a link appears and replies to each message, and a message
/// containing "fail" fails to send. Picked files upload after a moment (a name containing "fail"
/// fails) and the partner answers each with a file of their own, which downloads after a moment
/// when tapped. Each reply counts as unread until it is seen in the room.
/// With `unread`, a few rooms start with unread messages; with `editing`, Home starts in editing;
/// with `close`, Home has a Close button.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore
    @StateObject private var chatRooms = ChatRoomStore()
    private let invitesFail: Bool
    private let unread: Bool
    private let editing: Bool
    private let close: (() -> Void)?

    init(initialRooms: [Room] = [], invitesFail: Bool = false, unread: Bool = false, editing: Bool = false,
         close: (() -> Void)? = nil) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
        self.invitesFail = invitesFail
        self.unread = unread
        self.editing = editing
        self.close = close
    }

    var body: some View {
        RoomNavigation(rooms: rooms, chatRooms: chatRooms, addRoom: { rooms.addRoom() },
                       prepareInvite: prepareInvite,
                       deleteRoom: { id in
                           chatRooms.clear(id)
                           rooms.removeRoom(id)
                       },
                       messageActions: messageActions, updateRoom: { rooms.updateRoom($0) }, startsEditing: editing,
                       previewClose: close)
            .onAppear {
                guard unread else { return }
                for (room, count) in zip(rooms.rooms, [1, 12, 0, 150]) { chatRooms.setUnread(count, for: room.id) }
            }
    }

    private func messageActions(_ id: UUID) -> MessageActions {
        MessageActions(send: { text in send(text, in: id) },
                       retry: { message in
                           chatRooms.updateConversation(id) { $0.remove(message.id) }
                           if let file = message.file {
                               sendFile(name: file.name, size: file.size, in: id)
                           } else {
                               send(message.text, in: id)
                           }
                       },
                       delete: { message in
                           chatRooms.updateConversation(id) {
                               $0.remove(message.id)
                               if let itemID = message.itemID { $0.finishDeleting(itemID) }
                           }
                       },
                       clear: {
                           chatRooms.updateConversation(id) { conversation in
                               let removed = conversation.removeAll()
                               conversation.finishDeleting(removed)
                           }
                           chatRooms.setUnread(0, for: id)
                       },
                       seen: { messages in
                           var read: [Int64] = []
                           chatRooms.updateConversation(id) {
                               read = $0.markRead(Set(messages.compactMap(\.itemID)))
                               $0.confirmRead(Set(read))
                           }
                           chatRooms.setUnread(chatRooms.unreadCount(for: id) - read.count, for: id)
                       },
                       sendFiles: { files in files.map { sendFile(name: $0.name, size: $0.size, in: id) } },
                       download: { message in
                           chatRooms.updateConversation(id) { $0.setFileState(.downloading, of: message.id) }
                           Task {
                               try? await Task.sleep(for: .seconds(1.5))
                               // A photo or video arrives as the made-up photo, so it fades in sharp.
                               var downloaded = message
                               downloaded.file?.state = .ready
                               if message.file?.media != nil {
                                   downloaded.file?.url = DemoMessages.photoFile(name: "demo-photo-\(message.id).jpg")
                               } else if let voice = message.file?.voice {
                                   downloaded.file?.url = DemoMessages.voiceFile(seconds: voice.duration)
                               }
                               chatRooms.updateConversation(id) { $0.apply([downloaded]) }
                           }
                       },
                       sendPhotos: { photos in photos.map { sendPhoto($0, in: id) } },
                       sendVideos: { videos in videos.map { sendVideo($0, in: id) } },
                       sendVoice: { voice in sendVoice(voice, in: id) })
    }

    /// Shows a recorded voice message, stores it a moment later, as sending does, then the other
    /// person answers with one to download.
    private func sendVoice(_ voice: PickedVoice, in id: UUID) -> String {
        let size = (try? voice.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        let file = FileAttachment(name: voice.url.lastPathComponent, size: size, url: voice.url, state: .ready,
                                  voice: FileAttachment.Voice(duration: voice.duration))
        let message = ChatMessage.local(file: file)
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            let itemID = Int64.random(in: 1...Int64.max / 2)
            var stored = file
            stored.fileID = itemID
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: "", date: message.date, file: stored))
            }
            try? await Task.sleep(for: .seconds(1.5))
            let replyID = Int64.random(in: 1...Int64.max / 2)
            let reply = FileAttachment(fileID: replyID, name: "voice_reply.m4a", size: 96_000, state: .offered,
                                       voice: FileAttachment.Voice(duration: 7))
            chatRooms.updateConversation(id) {
                $0.apply([.stored(itemID: replyID, isOutgoing: false, text: "", date: .now, file: reply, isUnread: true)])
            }
        }
        return message.id
    }

    /// Shows a picked video from its compressed copy and stores it a moment later, as sending does.
    private func sendVideo(_ video: PickedVideo, in id: UUID) -> String {
        let size = (try? video.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        let media = FileAttachment.Media(kind: .video, preview: video.preview, aspectRatio: video.aspectRatio,
                                         duration: video.duration)
        let file = FileAttachment(name: video.url.lastPathComponent, size: size, url: video.url, state: .ready, media: media)
        let message = ChatMessage.local(file: file)
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            let itemID = Int64.random(in: 1...Int64.max / 2)
            var stored = file
            stored.fileID = itemID
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: "", date: message.date, file: stored))
            }
        }
        return message.id
    }

    /// Shows a picked photo from a temporary copy and stores it a moment later, as sending does;
    /// then the other person answers with a large photo to download.
    private func sendPhoto(_ photo: PickedPhoto, in id: UUID) -> String {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).jpg")
        try? photo.data.write(to: url)
        let media = FileAttachment.Media(kind: .photo, preview: photo.preview, aspectRatio: photo.aspectRatio)
        let file = FileAttachment(name: url.lastPathComponent, size: Int64(photo.data.count), url: url, state: .ready, media: media)
        let message = ChatMessage.local(file: file)
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            let itemID = Int64.random(in: 1...Int64.max / 2)
            var stored = file
            stored.fileID = itemID
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: "", date: message.date, file: stored))
            }
            // The other person answers with a large photo of their own, waiting to be downloaded.
            try? await Task.sleep(for: .seconds(1.5))
            let reply = FileAttachment(fileID: itemID + 1, name: "IMG_reply.jpg", size: 2_400_000, state: .offered,
                                       media: FileAttachment.Media(kind: .photo, preview: DemoMessages.photoPreview(),
                                                                   aspectRatio: 4.0 / 3))
            chatRooms.updateConversation(id) {
                $0.apply([.stored(itemID: itemID + 1, isOutgoing: false, text: "", date: .now, file: reply, isUnread: true)])
            }
            chatRooms.setUnread(chatRooms.unreadCount(for: id) + 1, for: id)
        }
        return message.id
    }

    @discardableResult
    private func sendFile(name: String, size: Int64, in id: UUID) -> String {
        let message = ChatMessage.local(file: FileAttachment(name: name, size: size, state: .ready))
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !name.localizedCaseInsensitiveContains("fail") else {
                chatRooms.updateConversation(id) { $0.markFailed(message.id) }
                return
            }
            let itemID = Int64.random(in: 1...Int64.max / 2)
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: "", date: message.date,
                                                     file: FileAttachment(fileID: itemID, name: name, size: size, state: .ready)))
            }
            try? await Task.sleep(for: .seconds(1.5))
            chatRooms.updateConversation(id) {
                $0.apply([.stored(itemID: itemID + 1, isOutgoing: false, text: "", date: .now,
                                  file: FileAttachment(fileID: itemID + 1, name: "Reply to \(name)", size: size / 2 + 1,
                                                       state: .offered), isUnread: true)])
            }
            chatRooms.setUnread(chatRooms.unreadCount(for: id) + 1, for: id)
        }
        return message.id
    }

    @discardableResult
    private func send(_ text: String, in id: UUID) -> String {
        let message = ChatMessage.local(text: text)
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            // A message with a link gains a made-up preview card a moment after it is sent, as one
            // sent for real does once its page has been read; "slow" takes the longest it may.
            var sentPreview: LinkPreview?
            if let page = MessageLinks.pageToPreview(in: text), !text.localizedCaseInsensitiveContains("no preview") {
                try? await Task.sleep(for: text.localizedCaseInsensitiveContains("slow") ? .seconds(3) : .milliseconds(1200))
                let preview = LinkPreview(address: page.absoluteString, title: "A made-up page about \(MessageLinks.siteName(of: page))",
                                          image: DemoMessages.photoPreview(width: 240, height: 126), aspectRatio: 240.0 / 126)
                chatRooms.updateConversation(id) { $0.setLinkPreview(preview, of: message.id) }
                sentPreview = preview
            }
            try? await Task.sleep(for: .milliseconds(300))
            guard !text.localizedCaseInsensitiveContains("fail") else {
                chatRooms.updateConversation(id) { $0.markFailed(message.id) }
                return
            }
            let itemID = Int64.random(in: 1...Int64.max / 2)
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: text, date: message.date,
                                                     linkPreview: sentPreview))
            }
            try? await Task.sleep(for: .seconds(1.5))
            chatRooms.updateConversation(id) {
                // A reply to a web link comes with a made-up preview of it, as a link message would.
                let preview = MessageLinks.previewTarget(text: text, address: "").map {
                    LinkPreview(address: $0.absoluteString, title: "A made-up page about \(MessageLinks.siteName(of: $0))",
                                image: DemoMessages.photoPreview(width: 240, height: 126), aspectRatio: 240.0 / 126)
                }
                $0.apply([.stored(itemID: itemID + 1, isOutgoing: false, text: "You said: \(text)", date: .now,
                                  linkPreview: preview, isUnread: true)])
            }
            chatRooms.setUnread(chatRooms.unreadCount(for: id) + 1, for: id)
        }
        return message.id
    }

    private func prepareInvite(_ id: UUID) async {
        guard chatRooms.state(for: id) == .creatingInvite,
              let room = rooms.rooms.first(where: { $0.id == id }) else { return }
        try? await Task.sleep(for: .seconds(1.5))
        if invitesFail {
            chatRooms.report(.invite, for: room)
            return
        }
        chatRooms.setState(.invite(InviteLink.shareURL(for: "https://smp.example/i#demo-\(id.uuidString.prefix(8))")),
                           for: id)
        Task {
            try? await Task.sleep(for: .seconds(4))
            guard case .invite = chatRooms.state(for: id) else { return }
            chatRooms.setState(.connecting, for: id)
            try? await Task.sleep(for: .seconds(2))
            if chatRooms.states[id] == .connecting { chatRooms.setState(.ready, for: id) }
        }
    }
}

/// Made-up conversations for previews: alternating senders, short and wrapping messages, a
/// file each way (one sent, one waiting to be downloaded), a large photo and a video from the
/// other person waiting to be downloaded, a voice message sent, and the last one failed.
enum DemoMessages {
    private static let lines = [
        "Hey! Is this the room?", "Yes, welcome 👋", "It's just us two in here",
        "Nice and quiet. Did you see the photos from the weekend? The light by the lake was unreal, I still can't believe how it turned out.",
        "Not yet, send them over", "Will do tonight", "Also, are we still on for Thursday?",
        "Thursday works. Same place as last time, or somewhere new? I'm open to anything as long as there's good coffee.",
        "Same place 😄", "Perfect",
    ]
    private static let failedLine = "This one didn't go through"
    /// Lines shown as files instead, by position: a video and a photo from the other person waiting
    /// to be downloaded, a voice message and a file sent here, and a file from the other person not
    /// downloaded yet.
    private static let files: [Int: FileAttachment] = [
        1: FileAttachment(fileID: 1, name: "VID_20261115_182240.mp4", size: 24_000_000, state: .offered,
                          media: FileAttachment.Media(kind: .video, preview: photoPreview(width: 160, height: 90),
                                                      aspectRatio: 16.0 / 9, duration: 42)),
        2: FileAttachment(fileID: 2, name: "voice_20261115_181502.m4a", size: 48_000, url: voiceFile(seconds: 12), state: .ready,
                          voice: FileAttachment.Voice(duration: 12)),
        4: FileAttachment(fileID: 4, name: "IMG_20261115_183012.jpg", size: 2_400_000, state: .offered,
                          media: FileAttachment.Media(kind: .photo, preview: photoPreview(), aspectRatio: 4.0 / 3)),
        5: FileAttachment(fileID: 5, name: "Weekend at the lake.zip", size: 48_200_000, state: .ready),
        7: FileAttachment(fileID: 7, name: "Thursday menu.pdf", size: 312_000, state: .offered),
    ]

    /// A made-up voice message of the given length, written to a temporary file: bursts of a
    /// rising and falling tone with pauses, so its waveform has the shape of speech.
    static func voiceFile(seconds: Int) -> URL {
        let url = URL.temporaryDirectory.appending(path: "demo-voice-\(seconds).m4a")
        guard !FileManager.default.fileExists(atPath: url.path) else { return url }
        let rate = VoiceFile.sampleRate
        let samples = (0..<Int(Double(seconds) * rate)).map { index -> Float in
            let time = Double(index) / rate
            let syllable = max(0, sin(time * 2 * .pi * 1.7)) * (0.5 + 0.5 * sin(time * 0.9))
            return Float(0.3 * syllable * sin(2 * .pi * (180 + 40 * sin(time * 3)) * time))
        }
        if let written = VoiceFile.encode(samples, sampleRate: rate) {
            try? FileManager.default.moveItem(at: written, to: url)
        }
        return url
    }

    /// A made-up photo: a sunset over water, as a JPEG of the given size. Small, it stands in for a
    /// message's preview; large, for the photo itself. Each size is drawn once and then reused.
    static func photoPreview(width: CGFloat = 160, height: CGFloat = 120) -> Data {
        let size = CGSize(width: width, height: height)
        let key = "\(width)x\(height)"
        if let cached = photos[key] { return cached }
        let data = drawPhoto(size)
        photos[key] = data
        return data
    }

    private static var photos: [String: Data] = [:]

    private static func drawPhoto(_ size: CGSize) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.7) { context in
            let colors = [UIColor.systemOrange.cgColor, UIColor.systemPink.cgColor, UIColor.systemIndigo.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            UIColor.systemYellow.setFill()
            context.cgContext.fillEllipse(in: CGRect(x: size.width * 0.6, y: size.height * 0.3,
                                                     width: size.height * 0.25, height: size.height * 0.25))
        }
    }

    /// A made-up one-page PDF written to a temporary file, as a document on this device: a heading
    /// and lines of grey text standing in for a plan.
    static func pdfFile() -> URL {
        let url = URL.temporaryDirectory.appending(path: "Trip plan.pdf")
        guard !FileManager.default.fileExists(atPath: url.path) else { return url }
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        try? UIGraphicsPDFRenderer(bounds: page).writePDF(to: url) { context in
            context.beginPage()
            ("Trip plan" as NSString).draw(at: CGPoint(x: 60, y: 60), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 40)])
            UIColor.systemTeal.setFill()
            UIBezierPath(roundedRect: CGRect(x: 60, y: 130, width: 492, height: 200), cornerRadius: 12).fill()
            UIColor.systemGray4.setFill()
            for line in 0..<14 {
                let width: CGFloat = line % 4 == 3 ? 300 : 492
                UIBezierPath(roundedRect: CGRect(x: 60, y: 370 + CGFloat(line) * 26, width: width, height: 12), cornerRadius: 6).fill()
            }
        }
        return url
    }

    /// A made-up photo written to a temporary file, as a photo on this device.
    static func photoFile(name: String) -> URL {
        let url = URL.temporaryDirectory.appending(path: name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? photoPreview(width: 1600, height: 1200).write(to: url)
        }
        return url
    }

    /// A conversation ending `endingDaysAgo` days before today, spread back over several days so
    /// the time headers show each kind of day: the latest few messages today, a few yesterday, a few
    /// earlier this week and this season, and the rest in earlier years, a month apart. Within a
    /// day, quick follow-ups mix with pauses of a few minutes, and the last message comes after a
    /// pause of two and a half hours, so it gets a time header of its own.
    /// `unread` marks that many of the latest messages from the other person as not yet read.
    static func conversation(count: Int = lines.count + 1, endingDaysAgo: Int = 0, unread: Int = 0) -> [ChatMessage] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let messages: [ChatMessage] = (0..<count).map { index in
            let isLast = index == count - 1 && count > 1
            let day = calendar.date(byAdding: .day, value: -(endingDaysAgo + daysAgo(count - 1 - index)), to: today) ?? today
            let file = isLast ? nil : files[index]
            return .stored(itemID: Int64(index), isOutgoing: isLast || index % 3 != 1,
                           text: isLast || file != nil ? (isLast ? failedLine : "") : lines[index % lines.count],
                           date: day.addingTimeInterval(9 * 3600 + time(index) + (isLast ? 9000 : 0)),
                           isFailed: isLast, file: file)
        }
        let unreadIDs = Set(messages.filter { !$0.isOutgoing }.suffix(unread).map(\.id))
        return messages.map { message in
            var message = message
            message.isUnread = unreadIDs.contains(message.id)
            return message
        }
    }

    /// Seconds after the start of the day: a mix of quick follow-ups and pauses of a few minutes,
    /// so both spacings between one sender's messages show.
    private static func time(_ index: Int) -> TimeInterval {
        let gaps: [TimeInterval] = [25, 40, 150, 20, 30, 600, 45]
        return (0..<index).reduce(0) { $0 + gaps[$1 % gaps.count] }
    }

    /// How many days before the conversation's last day a message falls, counted from the end.
    private static func daysAgo(_ fromEnd: Int) -> Int {
        switch fromEnd {
        case ..<3: 0
        case ..<6: 1
        case ..<9: 4
        case ..<12: 45
        default: 400 + (fromEnd - 12) / 5 * 30
        }
    }
}

#endif
