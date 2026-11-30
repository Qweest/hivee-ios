#if os(iOS)
import SwiftUI

/// How one kind of message is drawn inside its row: the outline the row starts it from, lifts on
/// long-press, takes taps in and clips it to, and the bubble filling that outline, if any. Text and
/// voice messages are bubbles; a photo or video is its picture; a file is its icon with its name
/// under it, and its outline is just the icon.
struct MessageLook: Equatable {
    /// The outline's corner radius; half its size makes a circle.
    var cornerRadius: CGFloat
    /// Whether the outline has the tail when the message ends a run.
    var hasTail: Bool
    /// The bubble behind the message, or nil for a message that draws its own look.
    var bubble: Bubble?
    /// The outline's size, at the top middle of the message, for a message whose outline is only
    /// part of it (a file's icon, above its name); nil when the outline is the whole message.
    var outlineSize: CGSize? = nil

    /// The look of a bubble: the room between its edge and what it holds. Its color follows the
    /// sender (see `MessageBubble`).
    struct Bubble: Equatable {
        var insets: EdgeInsets
    }

    /// A bubble's corner radius, for contents that follow its corners.
    static let bubbleCornerRadius: CGFloat = 18
    /// Text sits this far in from its bubble's edge.
    static let textInsets = EdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 14)
    /// A voice message's play button sits as far from the bubble's edge at the top, side and
    /// bottom, following its corner.
    static let voiceInsets = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 14)

    /// Whether a bubble fills the message's outline.
    var isBubble: Bool { bubble != nil }

    /// Where the outline sits within a message of the given frame.
    func outline(in frame: CGRect) -> CGRect {
        guard let outlineSize else { return frame }
        return CGRect(x: frame.midX - outlineSize.width / 2, y: frame.minY,
                      width: outlineSize.width, height: outlineSize.height)
    }

    static func `for`(_ message: ChatMessage) -> MessageLook {
        if let file = message.file, file.media == nil, file.voice == nil {
            let side = FileContent.pictureSide
            return MessageLook(cornerRadius: FileContent.pictureCornerRadius, hasTail: false, bubble: nil,
                               outlineSize: CGSize(width: side, height: side))
        }
        if let media = message.file?.media {
            // The picture is the message: no bubble, no tail, its own corners.
            return MessageLook(cornerRadius: MediaContent.cornerRadius(for: media.kind), hasTail: false, bubble: nil)
        }
        let insets: EdgeInsets = message.file?.voice != nil ? voiceInsets : textInsets
        return MessageLook(cornerRadius: bubbleCornerRadius, hasTail: true, bubble: Bubble(insets: insets))
    }
}

/// The look of a text message: the accent color with white text for the user's own, white with
/// dark text for the other person's (a dark gray with light text in dark appearance), filling the
/// given outline, with the content inset from its edge. Voice messages, which still sit in a
/// bubble, get the same.
struct MessageBubble: ViewModifier {
    let bubble: MessageLook.Bubble?
    let isOutgoing: Bool
    /// The outline it fills, as it is drawn this frame (while launching, larger or smaller).
    let shape: MessageShape

    func body(content: Content) -> some View {
        if let bubble {
            content
                .foregroundStyle(isOutgoing ? .white : .primary)
                .padding(bubble.insets)
                .background { shape.fill(Self.fill(isOutgoing: isOutgoing)) }
        } else {
            content
        }
    }

    /// A bubble's color for its sender.
    static func fill(isOutgoing: Bool) -> Color {
        isOutgoing ? .accentColor : Color(uiColor: .tertiarySystemBackground)
    }
}

extension FileAttachment {
    /// What it is, in words: “photo”, “video”, “voice message” or “file”.
    var noun: String {
        if voice != nil { return "voice message" }
        return switch media?.kind {
        case .photo: "photo"
        case .video: "video"
        case nil: "file"
        }
    }
}

/// A message's long-press menu items, handed to content that puts the menu on part of itself.
struct MessageMenuItems {
    let items: () -> AnyView
}

extension EnvironmentValues {
    /// The menu for content to put on the part of it that lifts; nil when the whole message has it.
    @Entry var messageMenu: MessageMenuItems?
}

/// What a message shows, by kind: its text (one to three emoji shown big), a photo or video, a
/// voice message, or a file.
struct MessageContent: View {
    let message: ChatMessage
    var download: () -> Void = {}
    /// A message of only a few emoji shows them at this size, growing with the user's text size.
    @ScaledMetric(relativeTo: .body) private var emojiSize: CGFloat = 40

    /// A text message of one to three emoji, shown big.
    static func isEmojiOnly(_ message: ChatMessage) -> Bool {
        message.file == nil && EmojiOnly.count(in: message.text) != nil
    }

    var body: some View {
        if let file = message.file, let media = file.media {
            MediaContent(file: file, media: media, download: download)
        } else if let file = message.file, let voice = file.voice {
            VoiceContent(messageID: message.id, file: file, voice: voice, isOutgoing: message.isOutgoing)
        } else if let file = message.file {
            FileContent(file: file, download: download)
        } else if Self.isEmojiOnly(message) {
            Text(message.text)
                .font(.system(size: emojiSize))
        } else {
            Text(message.text)
        }
    }
}
#endif
