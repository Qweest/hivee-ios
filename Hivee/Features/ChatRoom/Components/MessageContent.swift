#if os(iOS)
import SwiftUI

/// How one kind of message is drawn inside its row: the outline the row starts it from, lifts on
/// long-press, takes taps in and clips it to, and the bubble filling that outline, if any. Text and
/// voice messages are bubbles, except a few emoji on their own, which sit straight on the room; a
/// photo or video is its picture; a file is its icon with its name under it, and its outline is
/// just the icon.
struct MessageLook: Equatable {
    /// The outline's corner radius; half its size makes a circle.
    var cornerRadius: CGFloat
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
            return MessageLook(cornerRadius: FileContent.pictureCornerRadius, bubble: nil,
                               outlineSize: CGSize(width: side, height: side))
        }
        if let media = message.file?.media {
            // The picture is the message: no bubble, its own corners.
            return MessageLook(cornerRadius: MediaContent.cornerRadius(for: media.kind), bubble: nil)
        }
        if MessageContent.isEmojiOnly(message) {
            // Big emoji are the message, as a sticker would be. The outline is never drawn: it is the
            // tap area; the long-press lifts the emoji alone (`EmojiOutline`).
            return MessageLook(cornerRadius: bubbleCornerRadius, bubble: nil)
        }
        let insets: EdgeInsets = message.file?.voice != nil ? voiceInsets : textInsets
        return MessageLook(cornerRadius: bubbleCornerRadius, bubble: Bubble(insets: insets))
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
                .foregroundStyle(Self.textColor(isOutgoing: isOutgoing))
                .padding(bubble.insets)
                .background { shape.fill(Self.fill(isOutgoing: isOutgoing)) }
        } else {
            content
        }
    }

    /// The color of a bubble's text for its sender.
    static func textColor(isOutgoing: Bool) -> Color { isOutgoing ? .white : .primary }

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

/// The drawn pixels of a few big emoji, as a shape over the text's frame. A long-press lifts only
/// what is inside its shape and fills the rest with a plain backdrop, which would show as a
/// rounded plate behind the emoji; traced pixel by pixel, nothing but the emoji lifts.
struct EmojiOutline: Shape {
    /// The emoji's pixels, in a unit square standing for the text's frame.
    let unitPath: Path

    @MainActor init(text: String) {
        unitPath = Self.unitPath(for: text)
    }

    func path(in rect: CGRect) -> Path {
        unitPath.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width, y: rect.height))
    }

    /// The size the emoji are traced at: as many pixels as a big emoji has on a 3× screen.
    private static let traceSize: CGFloat = 180
    /// Pixels fainter than this (of 255) are left out: only the softest edge, which the backdrop
    /// can't show through anyway.
    private static let minimumAlpha: UInt8 = 8
    @MainActor private static var traced: [String: Path] = [:]

    /// Traced once per text, by SwiftUI itself, so the pixels sit where the message draws them.
    @MainActor private static func unitPath(for text: String) -> Path {
        if let path = traced[text] { return path }
        let renderer = ImageRenderer(content: Text(text).font(.system(size: traceSize)))
        renderer.scale = 1
        guard let image = renderer.cgImage, image.width > 0, image.height > 0 else { return Path() }
        let width = image.width, height = image.height
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drew = alpha.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drew else { return Path() }
        // Each row's runs of drawn pixels, as thin rectangles; the context's rows run top down.
        var path = Path()
        let unitX = 1 / CGFloat(width), unitY = 1 / CGFloat(height)
        for row in 0..<height {
            var start: Int?
            for column in 0...width {
                let isDrawn = column < width && alpha[row * width + column] > minimumAlpha
                if isDrawn, start == nil { start = column }
                if !isDrawn, let first = start {
                    path.addRect(CGRect(x: CGFloat(first) * unitX, y: CGFloat(row) * unitY,
                                        width: CGFloat(column - first) * unitX, height: unitY))
                    start = nil
                }
            }
        }
        traced[text] = path
        return path
    }
}

/// A text message's text with its link's preview card under it, if it has one. The text is as
/// wide as it would be on its own, so it never wraps differently once a card arrives; the card is
/// as wide as the text, and no narrower than `cardWidth` where the row has that much room.
struct TextWithCard: Layout {
    var spacing: CGFloat
    var cardWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first?.sizeThatFits(proposal) else { return .zero }
        guard subviews.count > 1 else { return text }
        let width = max(text.width, min(cardWidth, proposal.width ?? cardWidth))
        let card = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width, height: text.height + spacing + card.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let text = subviews.first else { return }
        let across = ProposedViewSize(width: bounds.width, height: nil)
        text.place(at: bounds.origin, proposal: across)
        guard subviews.count > 1 else { return }
        let y = bounds.minY + text.sizeThatFits(across).height + spacing
        subviews[1].place(at: CGPoint(x: bounds.minX, y: y), proposal: across)
    }
}

/// What a message shows, by kind: its text (one to three emoji shown big, without a bubble), a photo or video, a
/// voice message, or a file.
struct MessageContent: View {
    let message: ChatMessage
    var download: () -> Void = {}
    /// A file folded into a stack: drawn solid while it waits, and only the top one with its name.
    var isCard = false
    var showsDetails = true
    /// A photo or video in a strip: the size it is laid out at, such as a stack's card.
    var cardSize: CGSize? = nil
    /// A message of only a few emoji shows them at this size, growing with the user's text size.
    @ScaledMetric(relativeTo: .body) private var emojiSize: CGFloat = 60

    /// A text message of one to three emoji, shown big.
    static func isEmojiOnly(_ message: ChatMessage) -> Bool {
        message.file == nil && EmojiOnly.count(in: message.text) != nil
    }

    var body: some View {
        if let file = message.file, let media = file.media {
            MediaContent(file: file, media: media, size: cardSize, download: download)
        } else if let file = message.file, let voice = file.voice {
            VoiceContent(messageID: message.id, file: file, voice: voice, isOutgoing: message.isOutgoing)
        } else if let file = message.file {
            FileContent(file: file, download: download, isCard: isCard, showsDetails: showsDetails)
        } else if Self.isEmojiOnly(message) {
            Text(message.text)
                .font(.system(size: emojiSize))
        } else {
            // A message written here gains its card a moment after it is sent, so the text keeps
            // its place and its lines, and the card comes in under it (`TextWithCard`).
            let target = Self.previewTarget(of: message)
            TextWithCard(spacing: LinkPreviewCard.Metrics.gap, cardWidth: LinkPreviewCard.Metrics.width) {
                text
                if let preview = message.linkPreview, let target {
                    LinkPreviewCard(preview: preview, target: target)
                        .transition(.opacity)
                }
            }
            // The card is laid out at its full size from the start, so while the bubble grows to
            // it the part still outside is cut off. Plain text is left room out to the bubble's edge.
            .clipShape(Rectangle().inset(by: target == nil ? -MessageLook.textInsets.top : 0))
        }
    }

    @ViewBuilder private var text: some View {
        if let linked = Self.linkedText(message.text) {
            Text(linked)
                // Links keep the text's color, and are told apart by their underline: the system's
                // blue can't be read on the user's own bubbles.
                .tint(MessageBubble.textColor(isOutgoing: message.isOutgoing))
        } else {
            Text(message.text)
        }
    }

    /// The page a text message's preview card opens, if it has a preview that can be shown.
    static func previewTarget(of message: ChatMessage) -> URL? {
        guard message.file == nil, !isEmojiOnly(message), let preview = message.linkPreview else { return nil }
        return MessageLinks.previewTarget(text: message.text, address: preview.address)
    }

    /// The links of a text message, which can be tapped; none for any other kind of message.
    static func links(in message: ChatMessage) -> [MessageLink] {
        message.file == nil && !isEmojiOnly(message) ? MessageLinks.links(in: message.text) : []
    }

    /// The text with its links underlined and tappable, or nil when it has none. Found once per
    /// text, as rows are drawn again whenever anything about them changes.
    private static func linkedText(_ text: String) -> AttributedString? {
        if let known = linked[text] { return known }
        var attributed: AttributedString?
        let links = MessageLinks.links(in: text)
        if !links.isEmpty {
            var marked = AttributedString(text)
            for link in links {
                guard let range = Range(link.range, in: marked) else { continue }
                marked[range].link = link.url
                marked[range].swiftUI.underlineStyle = .single
            }
            attributed = marked
        }
        if linked.count >= maxRemembered { linked.removeAll() }
        linked[text] = .some(attributed)
        return attributed
    }

    @MainActor private static var linked: [String: AttributedString?] = [:]
    /// More texts than a room loads at once; past it the memory starts over.
    private static let maxRemembered = 400
}
#endif
