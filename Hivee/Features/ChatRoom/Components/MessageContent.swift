#if os(iOS)
import SwiftUI

/// How one kind of message is drawn inside its row: the outline the row starts it from, lifts on
/// long-press, takes taps in and clips it to, and the bubble filling that outline, if any. A text
/// message is a bubble; for now so is every other kind, each until it gets its own look.
struct MessageLook: Equatable {
    /// The outline's corner radius; half its size makes a circle.
    var cornerRadius: CGFloat
    /// Whether the outline has the tail when the message ends a run.
    var hasTail: Bool
    /// The bubble behind the message, or nil for a message that draws its own look.
    var bubble: Bubble?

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

    static func `for`(_ message: ChatMessage) -> MessageLook {
        let insets: EdgeInsets = if message.file?.voice != nil { voiceInsets }
            else if message.file?.media != nil { EdgeInsets() }
            else { textInsets }
        return MessageLook(cornerRadius: bubbleCornerRadius, hasTail: true, bubble: Bubble(insets: insets))
    }
}

/// The look of a text message: the accent color with white text for the user's own, white with
/// dark text for the other person's (a dark gray with light text in dark appearance), filling the
/// given outline, with the content inset from its edge. Messages of other kinds that still sit in a
/// bubble get the same.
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
                .background { shape.fill(isOutgoing ? Color.accentColor : Color(uiColor: .tertiarySystemBackground)) }
        } else {
            content
        }
    }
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
            FileRow(file: file, isOutgoing: message.isOutgoing)
        } else if Self.isEmojiOnly(message) {
            Text(message.text)
                .font(.system(size: emojiSize))
        } else {
            Text(message.text)
        }
    }
}

/// A file in its bubble: its status button (a download arrow while it waits to be downloaded, a
/// spinner while it downloads, and a document once it is here, yours from the start) beside its
/// name and size. A file that can't be on this device keeps its document; the badge beside it says so.
struct FileRow: View {
    let file: FileAttachment
    let isOutgoing: Bool

    private var symbol: String {
        file.state == .offered ? "arrow.down.circle.fill" : "document.circle.fill"
    }

    static func sizeText(_ size: Int64) -> String {
        size.formatted(.byteCount(style: .file))
    }

    var body: some View {
        HStack(spacing: 10) {
            FileStatusIcon(symbol: symbol, isLoading: file.state == .downloading, isOutgoing: isOutgoing)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .lineLimit(2)
                    .truncationMode(.middle)
                Text(Self.sizeText(file.size))
                    .font(.caption)
                    .opacity(0.7)
            }
        }
    }
}
#endif
