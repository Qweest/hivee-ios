#if os(iOS)
import SwiftUI
import UIKit

/// One message: the user's own on the right in the accent color, the other person's on the left
/// in white, or a dark gray in dark appearance. The last message of a quick run from one sender has
/// a tail at its bottom corner on the sender's side. A band across its top trailing corner marks
/// a message that failed to send (red, “Not sent”) or a file that can't be on this device (gray,
/// “Unavailable”).
/// Long-pressing opens the native menu: Copy (text only), Retry for a failed message, and Delete.
///
/// A file message shows the file instead of text: a document symbol (yours from the moment it is
/// picked, while it uploads), or a spinner while it downloads, beside its name and, below it in smaller gray text, its size. A file from the other
/// person that is not downloaded yet shows a download arrow instead, and tapping it downloads it.
/// Tapping a file that is on this device opens it, and its long-press menu can share it.
///
/// A message just sent here starts as the control it was sent from (the composer's field, or the
/// Files button): on its first frame it is drawn over the control, at its size and corners, then
/// rises into its own place on the shared spring, moving sideways without overshoot, while its
/// shape eases to its own size. Its row has its final size from the start, so nothing around it
/// moves; only the drawing does. The contents are laid out once, at their final size: typed text
/// starts lined up with the field's and travels along; a file fades in, clipped to the shape.
struct MessageBubble: View {
    let message: ChatMessage
    var retry: () -> Void = {}
    var delete: () -> Void = {}
    var download: () -> Void = {}
    var open: () -> Void = {}
    /// The control it was sent from, while waiting to start from it.
    @State private var launchSource: LaunchSource?
    /// How long it waits before leaving, so messages sent together leave one after another.
    private let launchDelay: TimeInterval
    /// How far the bubble starts from its place, and how much bigger its shape starts.
    @State private var launch: Launch?
    /// Shown once its place has settled, at the field.
    @State private var isLaunched = false
    @State private var isMovedAcross = false
    @State private var isMovedUp = false
    @State private var isResized = false
    /// False while a message waits to be seen (one from the other person, or one just retried): it
    /// is drawn small and off to its own side, and pops into place when the list sets it to true.
    let isRevealed: Bool
    /// Whether it ends a quick run from its sender, so it has the tail.
    let hasTail: Bool
    /// A band across the top trailing corner, such as “Unavailable”.
    let band: Band?

    /// A short word on a band across the bubble's corner: its text, its text size in points at
    /// the default text size (it grows and shrinks with the user's text size), and its color.
    struct Band: Equatable {
        var text: String
        var textSize: CGFloat = 9
        var color: Color = .red.opacity(0.75)

        /// A message of ours that failed to send: red, the one state to act on (Retry).
        static let failed = Band(text: "Not sent")
        /// A file, photo or video that can't be on this device: gray, a fact rather than an error.
        static let unavailable = Band(text: "Unavailable", color: Color(white: 0.4).opacity(0.85))

        /// The band a message shows, if any: a failure first, since it can be retried.
        static func `for`(_ message: ChatMessage) -> Band? {
            if message.isFailed { return .failed }
            if message.file?.state == .unavailable { return .unavailable }
            return nil
        }
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A message of only a few emoji shows them at this size, growing with the user's text size.
    @ScaledMetric(relativeTo: .body) private var emojiSize: CGFloat = 40

    /// A text message of one to three emoji, shown big.
    private var isEmojiOnly: Bool { message.file == nil && EmojiOnly.count(in: message.text) != nil }

    init(message: ChatMessage, retry: @escaping () -> Void = {}, delete: @escaping () -> Void = {},
         download: @escaping () -> Void = {}, open: @escaping () -> Void = {}, isRevealed: Bool = true,
         hasTail: Bool = true, band: Band? = nil, launchFrom source: LaunchSource? = nil,
         launchDelay: TimeInterval = 0) {
        self.message = message
        self.retry = retry
        self.delete = delete
        self.download = download
        self.open = open
        _launchSource = State(initialValue: source)
        self.launchDelay = launchDelay
        self.isRevealed = isRevealed
        self.hasTail = hasTail
        self.band = band
    }

    /// Where the bubble starts relative to its place: how far away, how much bigger or smaller,
    /// the source's corner radius, and where its contents start, all taken from the source as it
    /// reported itself.
    private struct Launch: Equatable {
        var offset: CGSize
        var grow: CGSize
        var cornerRadius: CGFloat
        var textShift: CGSize
        /// The contents fade in, rather than show from the start.
        var fadesIn: Bool
        /// The contents are clipped to the shape, rather than travel lined up with the source's.
        var clips: Bool
    }

    private enum Metrics {
        static let cornerRadius: CGFloat = 18
        /// Space kept on the other side, so long messages still read as one person's.
        static let oppositeInset: CGFloat = 48
        /// The widest a bubble gets, so lines stay readable on iPad and other wide screens.
        static let maxWidth = ReadableWidth.max
        static let insets = EdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 14)
        /// A voice message's play button sits as far from the bubble's edge at the top, side and
        /// bottom, following its corner.
        static let voiceInsets = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 14)
        /// How long a just-sent row gets to settle in the list before it starts from the field.
        static let settleDelay: TimeInterval = 0.05
        /// How small a message from the other person starts when it pops in.
        static let popScale: CGFloat = 0.4
    }

    /// The bubble's corner radius, for contents that follow its corners.
    static let cornerRadius = Metrics.cornerRadius

    private var shape: BubbleShape {
        BubbleShape(grow: .zero, cornerRadius: Metrics.cornerRadius, tail: tail)
    }

    private var tail: BubbleShape.Tail {
        hasTail ? (message.isOutgoing ? .trailing : .leading) : .none
    }

    var body: some View {
        HStack(spacing: 0) {
            if message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
            WidthLimit(Metrics.maxWidth) { bubble }
            if !message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
        }
    }

    /// The bubble's shape with its contents and band, as it is drawn while it launches.
    private var surface: some View {
        let atField = launch != nil
        let launchShape = BubbleShape(grow: atField && !isResized ? launch!.grow : .zero,
                                      cornerRadius: atField && !isResized ? launch!.cornerRadius : Metrics.cornerRadius,
                                      tail: tail)
        let insets: EdgeInsets = message.file?.voice != nil ? Metrics.voiceInsets
            : message.file?.media == nil ? Metrics.insets : EdgeInsets()
        let textColor: Color = message.isOutgoing ? .white : .primary
        let fill: Color = message.isOutgoing ? .accentColor : Color(uiColor: .tertiarySystemBackground)
        let textShift: CGSize = atField && !isResized ? launch!.textShift : .zero
        let contentOpacity: Double = launch?.fadesIn == true && !isResized ? 0 : 1
        return content
            .foregroundStyle(textColor)
            .offset(textShift)
            .opacity(contentOpacity)
            .padding(insets)
            .background { launchShape.fill(fill) }
            // Contents larger than the source it starts from stay inside the growing shape.
            .modifier(LaunchClip(shape: launch?.clips == true ? launchShape : nil))
            .overlay { bandOverlay }
    }

    /// Across the top trailing corner, clipped by the bubble, over whatever is there.
    private var bandOverlay: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
            if let band {
                CornerBand(band: band)
                    .transition(.opacity)
            }
        }
        .clipShape(shape)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: band)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var menuItems: some View {
        if message.file == nil {
            Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
        }
        if let file = message.file, file.canOpen, let url = file.url {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
        if message.isFailed {
            Button("Retry", systemImage: "arrow.clockwise", action: retry)
        }
        Button("Delete", systemImage: "trash", role: .destructive) {
            if VoicePlayer.shared.messageID == message.id { VoicePlayer.shared.stop() }
            delete()
        }
    }

    private var spokenLabel: String { message.isOutgoing ? "You: \(spokenContent)" : spokenContent }
    private var spokenValue: String { message.isFailed ? "Not sent" : isPlayingVoice ? "Playing" : fileStateDescription }
    private var isButton: Bool { message.file?.state == .offered || message.file?.canOpen == true }

    private var spokenHint: String {
        guard let file = message.file else { return "" }
        if file.state == .offered { return "Downloads the \(fileNoun)" }
        guard file.canOpen else { return "" }
        if file.voice == nil { return "Opens the \(fileNoun)" }
        return isPlayingVoice ? "Pauses the voice message" : "Plays the voice message"
    }

    private var bubble: some View {
        let launchOffset: CGSize = launch.map {
            CGSize(width: isMovedAcross ? 0 : $0.offset.width, height: isMovedUp ? 0 : $0.offset.height)
        } ?? .zero
        let bubbleOpacity: Double = launchSource != nil && !isLaunched ? 0 : 1
        return surface
            .modifier(LaunchMeasure(isMeasuring: launchSource != nil && !isLaunched, measured: place))
            .offset(x: launchOffset.width)
            .offset(y: launchOffset.height)
            // Hidden for the few frames until its place in the list settles.
            .opacity(bubbleOpacity)
            .modifier(PopIn(isRevealed: isRevealed, fromTrailing: message.isOutgoing, scale: Metrics.popScale,
                            reduceMotion: reduceMotion))
            .contentShape(.contextMenuPreview, shape)
            .contentShape(.interaction, shape)
            .onTapGesture(perform: activate)
            .contextMenu { menuItems }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(spokenValue)
            .accessibilityAddTraits(isButton ? .isButton : [])
            .accessibilityHint(spokenHint)
            // What a tap does, rather than a tap in the bubble's middle, which on a voice message
            // is its waveform and would play from halfway.
            .accessibilityAction(.default, activate)
    }

    /// Downloads a file waiting to be downloaded, plays or pauses a voice message in its bubble,
    /// and opens any other file on this device.
    private func activate() {
        guard let file = message.file else { return }
        if file.state == .offered {
            download()
        } else if file.voice != nil {
            if file.canOpen, let url = file.url { VoicePlayer.shared.toggle(message.id, url: url) }
        } else if file.canOpen {
            open()
        }
    }

    @ViewBuilder
    private var content: some View {
        if let file = message.file, let media = file.media {
            MediaContent(file: file, media: media, download: download)
        } else if let file = message.file, let voice = file.voice {
            VoiceContent(messageID: message.id, file: file, voice: voice, isOutgoing: message.isOutgoing)
        } else if let file = message.file {
            FileRow(file: file, isOutgoing: message.isOutgoing)
        } else if isEmojiOnly {
            Text(message.text)
                .font(.system(size: emojiSize))
        } else {
            Text(message.text)
        }
    }

    private var isPlayingVoice: Bool {
        message.file?.voice != nil && VoicePlayer.shared.messageID == message.id && VoicePlayer.shared.isPlaying
    }

    private var spokenContent: String {
        guard let file = message.file else { return message.text }
        if let voice = file.voice { return "Voice message, \(MessagePills.length(voice.duration))" }
        if let media = file.media {
            guard media.kind == .video else { return "Photo" }
            return "Video, \(MessagePills.length(media.duration ?? 0))"
        }
        return "File, \(file.name), \(FileRow.sizeText(file.size))"
    }

    private var fileNoun: String {
        if message.file?.voice != nil { return "voice message" }
        return switch message.file?.media?.kind {
        case .photo: "photo"
        case .video: "video"
        case nil: "file"
        }
    }

    private var fileStateDescription: String {
        switch message.file?.state {
        case .downloading: "Downloading"
        // Media shows its size only while it waits, so it is read then; a file's name and size
        // are in its label.
        case .offered: message.file?.media == nil && message.file?.voice == nil ? "Not downloaded"
            : "Not downloaded, \(FileRow.sizeText(message.file?.size ?? 0))"
        case .unavailable: "Unavailable"
        case .ready, nil: ""
        }
    }

    /// Places the bubble over its source, then lets it go: up on the shared spring, sideways without
    /// overshoot so it never passes the screen edge, and its shape easing to size without overshoot,
    /// so the text never sits outside it on a bounce.
    ///
    /// The list settles a new row over a frame or two (it first lays it out before keeping its
    /// end in view), so the start is measured again on every change until then; a first attempt
    /// that trusted the first measurement started about 42 points below the field.
    private func place(at frame: CGRect) {
        guard let source = launchSource else { return }
        // Big emoji can't line up with the field's smaller text, so they fade in like a file.
        let contents: LaunchSource.Contents = isEmojiOnly && source.contents != .fill ? .fadeIn : source.contents
        let alignedInsets: EdgeInsets? = if case .aligned(let insets) = contents { insets } else { nil }
        let isFirst = launch == nil
        // The measured frame includes the offset already applied; take it out, or each
        // correction would move what is measured next and never settle.
        let frame = frame.offsetBy(dx: -(launch?.offset.width ?? 0), dy: -(launch?.offset.height ?? 0))
        let heightChange = source.frame.height - frame.height
        let next = Launch(offset: CGSize(width: source.frame.minX - frame.minX, height: source.frame.minY - frame.minY),
                          // Text is never shorter than the bubble: a long message is taller than the field
                          // (which stops growing and scrolls), and its text would stick out of the shape.
                          // The extra height hangs below the field, behind the composer or keyboard.
                          // Faded-in contents are clipped, so the shape starts exactly the source's size.
                          grow: CGSize(width: source.frame.width - frame.width,
                                       height: alignedInsets == nil ? heightChange : max(0, heightChange)),
                          cornerRadius: source.cornerRadius,
                          textShift: alignedInsets.map { CGSize(width: $0.leading - Metrics.insets.leading,
                                                                height: $0.top - Metrics.insets.top) } ?? .zero,
                          fadesIn: contents == .fadeIn,
                          clips: alignedInsets == nil)
        // Rounding leaves tiny differences; reacting to them would update forever.
        if let launch, abs(launch.offset.width - next.offset.width) < 0.5,
           abs(launch.offset.height - next.offset.height) < 0.5 { return }
        launch = next
        guard isFirst else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.settleDelay + launchDelay) {
            isLaunched = true
            DispatchQueue.main.async {
                launchSource = nil
                withAnimation(Motion.spring) { isMovedUp = true }
                withAnimation(Motion.gentle) { isMovedAcross = true }
                withAnimation(Motion.gentle) { isResized = true }
            }
        }
    }
}

/// A band across a bubble's top trailing corner, at 45°, with a short word along it, such as
/// “Unavailable” on a file, photo or video that can't be on this device. Its thickness is its
/// text's plus a little padding, so larger text makes a thicker band, and `CornerBandLayout`
/// places it from the measured text so the whole word always shows; the bubble clips the long
/// strip behind it to its own edge.
struct CornerBand: View {
    let band: MessageBubble.Band
    /// Scales the band's text size with the user's text size, as caption 2 does.
    @ScaledMetric(relativeTo: .caption2) private var scale: CGFloat = 1

    private enum Metrics {
        static let horizontalPadding: CGFloat = 6
        static let verticalPadding: CGFloat = 2
        /// Long enough to cross any corner; the bubble clips the ends.
        static let stripLength: CGFloat = 1000
        /// How small the text may get to fit a small bubble.
        static let minimumScale: CGFloat = 0.5
    }

    var body: some View {
        CornerBandLayout {
            Text(band.text)
                .font(.system(size: band.textSize * scale, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(Metrics.minimumScale)
                .padding(.horizontal, Metrics.horizontalPadding)
                .padding(.vertical, Metrics.verticalPadding)
                // The strip behind the word runs far past it both ways, centered on it.
                .background { band.color.frame(width: Metrics.stripLength) }
                .rotationEffect(.degrees(45))
        }
    }
}

/// Places a 45° band over the top trailing corner of the space it is given, from the band's own
/// size (its padded text, before turning). A word of width w and height h fits inside the corner
/// when the band's middle is (w + h) / 2 in from the corner, measured square to the band: its edge
/// nearest the corner then crosses the corner exactly w long. If the space is too small for that,
/// the band is offered less width, and its text shrinks to fit.
struct CornerBandLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let band = subviews.first else { return }
        let root2 = 2.squareRoot()
        let ideal = band.sizeThatFits(.unspecified)
        // The word's far corners reach (w + h) / √2 down and in from the corner.
        let available = min(bounds.width, bounds.height) * root2 - ideal.height
        let size = band.sizeThatFits(ProposedViewSize(width: max(0, min(ideal.width, available)), height: ideal.height))
        let shift = (size.width + size.height) / 2 / root2
        band.place(at: CGPoint(x: bounds.maxX - shift, y: bounds.minY + shift), anchor: .center,
                   proposal: ProposedViewSize(size))
    }
}

/// A file in a bubble: its status button (a download arrow while it waits to be downloaded, a
/// spinner while it downloads, and a document once it is here, yours from the start) beside its
/// name and size. A file that can't be on this device keeps its document; the bubble's corner
/// band says so.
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

/// The bubble's rounded shape, drawn larger than its frame while it is still the field's size,
/// optionally with a tail: a small hook at one bottom corner that flares out past the side, its
/// tip level with the bottom, and curls back into the corner's own rounding. The tail is drawn
/// over the plain rounded shape, so the other corners are exactly those of a bubble without one.
/// It stays within the bubble's height and only reaches into the margin beside it.
struct BubbleShape: Shape {
    enum Tail { case none, leading, trailing }

    var grow: CGSize
    var cornerRadius: CGFloat
    var tail: Tail = .none

    private enum Metrics {
        /// How far the tip reaches past the bubble's side.
        static let reach: CGFloat = 5
        /// How far up the side and in along the bottom the tail replaces the rounded corner,
        /// starting and ending on the straight edges so it joins them smoothly.
        static let span: CGFloat = 28
        /// How high the underside curls up between the tip and the bottom edge.
        static let curl: CGFloat = 3.5
    }

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(grow.width, grow.height), cornerRadius) }
        set {
            grow = CGSize(width: newValue.first.first, height: newValue.first.second)
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width + grow.width, height: rect.height + grow.height)
        let path = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: body)
        guard tail != .none else { return path }
        // Drawn at the bottom-trailing corner; mirrored for the leading one. It covers the whole
        // corner, so its own outline replaces the corner's rounding there.
        let side = body.maxX, bottom = body.maxY
        // A one-line bubble is barely taller than its two corners: the tail then starts halfway up,
        // below the top corner's rounding.
        let rise = min(Metrics.span, body.height / 2), run = min(Metrics.span, body.width / 2)
        var hook = Path()
        hook.move(to: CGPoint(x: side, y: bottom - rise))
        // Straight down the side, flaring out to the tip.
        hook.addCurve(to: CGPoint(x: side + Metrics.reach, y: bottom),
                      control1: CGPoint(x: side, y: bottom - rise * 0.45),
                      control2: CGPoint(x: side + 1, y: bottom - 2))
        // Back under: curling up a little, then settling onto the bottom edge.
        hook.addCurve(to: CGPoint(x: side - run, y: bottom),
                      control1: CGPoint(x: side - 2, y: bottom - Metrics.curl),
                      control2: CGPoint(x: side - run * 0.5, y: bottom))
        // Closed inside the body, which covers the rest.
        hook.addLine(to: CGPoint(x: side - run, y: bottom - rise))
        hook.closeSubpath()
        if tail == .leading {
            hook = hook.applying(CGAffineTransform(translationX: body.midX, y: 0).scaledBy(x: -1, y: 1)
                .translatedBy(x: -body.midX, y: 0))
        }
        // A true union: mirroring reverses the hook's direction, and simply adding it would then
        // cut it out of the body where they overlap.
        return path.union(hook)
    }
}

/// Clips a launching bubble whose contents fade in to its growing shape; leaves every other bubble
/// as it is.
private struct LaunchClip: ViewModifier {
    let shape: BubbleShape?

    func body(content: Content) -> some View {
        if let shape {
            content.mask { shape.fill() }
        } else {
            content
        }
    }
}

/// Reports the bubble's frame on screen once, only while it is waiting to start from the field.
private struct LaunchMeasure: ViewModifier {
    let isMeasuring: Bool
    let measured: (CGRect) -> Void

    func body(content: Content) -> some View {
        if isMeasuring {
            content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { measured($0) }
        } else {
            content
        }
    }
}

/// Offers its content at most the given width and takes the content's own size, so short
/// messages stay short and long ones wrap at the limit.
private struct WidthLimit: Layout {
    let width: CGFloat

    init(_ width: CGFloat) { self.width = width }

    private func limited(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { min($0, width) } ?? width, height: proposal.height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(limited(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: limited(proposal))
    }
}

#if DEBUG
private let previewDate = Date(timeIntervalSince1970: 1_794_564_000)

/// Text and file messages, with runs, emoji-only messages, a failed message and each download state.
struct MessageBubbleGallery: View {
    var body: some View {
        // Quick runs end in one tail; the others each end their own run.
        ScrollView {
            VStack(spacing: 8) {
                MessageBubble(message: .stored(itemID: 1, isOutgoing: false, text: "Hey! Are we still on for tonight?", date: previewDate))
                MessageBubble(message: .stored(itemID: 2, isOutgoing: true, text: "Yes 🙌", date: previewDate), hasTail: false)
                // Emoji-only: one to three show big, one made of several parts counts as one, and a
                // fourth turns them back into ordinary text.
                MessageBubble(message: .stored(itemID: 11, isOutgoing: true, text: "🎉", date: previewDate), hasTail: false)
                MessageBubble(message: .stored(itemID: 13, isOutgoing: true, text: "👍👍👍", date: previewDate))
                MessageBubble(message: .stored(itemID: 12, isOutgoing: false, text: "😂😂", date: previewDate), hasTail: false)
                MessageBubble(message: .stored(itemID: 14, isOutgoing: false, text: "👨‍👩‍👧", date: previewDate), hasTail: false)
                MessageBubble(message: .stored(itemID: 15, isOutgoing: false, text: "🍋🌿🪐🦊", date: previewDate))
                MessageBubble(message: .stored(itemID: 3, isOutgoing: true, text: "This one has a lot more to say, so it wraps onto several lines and keeps some space on the left.", date: previewDate))
                MessageBubble(message: .stored(itemID: 4, isOutgoing: true, text: "This one didn't send", date: previewDate, isFailed: true),
                              band: .failed)
                MessageBubble(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "Trip plan.pdf", size: 2_400_000, state: .ready)), hasTail: false)
                MessageBubble(message: .stored(itemID: 6, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "Budget 2026.numbers", size: 184_000, state: .ready)))
                MessageBubble(message: .stored(itemID: 7, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "Photos from the weekend with a long name.zip", size: 640_000_000, state: .offered)), hasTail: false)
                MessageBubble(message: .stored(itemID: 8, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "notes.txt", size: 1_200, state: .downloading)), hasTail: false)
                MessageBubble(message: .stored(itemID: 9, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 5, name: "Old invoice.pdf", size: 96_000, state: .unavailable)), band: .unavailable)
                MessageBubble(message: .stored(itemID: 10, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 6, name: "Slides.key", size: 18_500_000, state: .ready)), band: .failed)
            }
            .padding(12)
        }
        .background(PreviewRoomColor())
    }
}

struct PhotoBubbleGallery: View {
    private let media = FileAttachment.Media(kind: .photo, preview: DemoMessages.photoPreview(), aspectRatio: 4.0 / 3)
    private let tall = FileAttachment.Media(kind: .photo, preview: DemoMessages.photoPreview(width: 90, height: 160), aspectRatio: 9.0 / 16)

    var body: some View {
        // Theirs waiting to be downloaded, downloading and unavailable, then one of ours on this
        // device, a tall one, and one that failed to send.
        ScrollView {
            VStack(spacing: 8) {
                MessageBubble(message: .stored(itemID: 1, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "IMG_1.jpg", size: 2_400_000, state: .offered, media: media)))
                MessageBubble(message: .stored(itemID: 2, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "IMG_2.jpg", size: 420_000, state: .downloading, media: media)))
                MessageBubble(message: .stored(itemID: 6, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 6, name: "IMG_6.jpg", size: 420_000, state: .unavailable, media: media)), band: .unavailable)
                MessageBubble(message: .stored(itemID: 3, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "IMG_3.jpg", size: 420_000,
                                                                    url: DemoMessages.photoFile(name: "preview-photo.jpg"),
                                                                    state: .ready, media: media)))
                MessageBubble(message: .stored(itemID: 4, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "IMG_4.jpg", size: 380_000, state: .ready, media: tall)))
                MessageBubble(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 5, name: "IMG_5.jpg", size: 410_000,
                                                                    url: DemoMessages.photoFile(name: "preview-photo.jpg"),
                                                                    state: .ready, media: media)), band: .failed)
            }
            .padding(12)
        }
        .background(PreviewRoomColor())
    }
}

struct VideoBubbleGallery: View {
    private let wide = FileAttachment.Media(kind: .video, preview: DemoMessages.photoPreview(width: 160, height: 90),
                                            aspectRatio: 16.0 / 9, duration: 42)
    private let tall = FileAttachment.Media(kind: .video, preview: DemoMessages.photoPreview(width: 90, height: 160),
                                            aspectRatio: 9.0 / 16, duration: 95)

    var body: some View {
        // Theirs waiting to be downloaded, downloading and unavailable, then two of ours on this
        // device (one tall) with the play symbol, and one that failed to send.
        ScrollView {
            VStack(spacing: 8) {
                MessageBubble(message: .stored(itemID: 1, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "VID_1.mp4", size: 24_000_000, state: .offered, media: wide)))
                MessageBubble(message: .stored(itemID: 2, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "VID_2.mp4", size: 6_400_000, state: .downloading, media: wide)))
                MessageBubble(message: .stored(itemID: 6, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 6, name: "VID_6.mp4", size: 6_400_000, state: .unavailable, media: wide)), band: .unavailable)
                MessageBubble(message: .stored(itemID: 3, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "VID_3.mp4", size: 6_400_000,
                                                                    url: DemoMessages.photoFile(name: "preview-video.jpg"),
                                                                    state: .ready, media: wide)))
                MessageBubble(message: .stored(itemID: 4, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "VID_4.mp4", size: 9_100_000,
                                                                    url: DemoMessages.photoFile(name: "preview-video.jpg"),
                                                                    state: .ready, media: tall)))
                MessageBubble(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 5, name: "VID_5.mp4", size: 5_800_000, state: .ready, media: wide)), band: .failed)
            }
            .padding(12)
        }
        .background(PreviewRoomColor())
    }
}

#Preview("Text and files") { MessageBubbleGallery() }
#Preview("Photos") { PhotoBubbleGallery() }
#Preview("Videos") { VideoBubbleGallery() }
#Preview("Text and files, dark, large text", traits: .darkLargeText()) { MessageBubbleGallery() }
#Preview("Photos, dark, large text", traits: .darkLargeText()) { PhotoBubbleGallery() }
#Preview("Videos, dark, large text", traits: .darkLargeText()) { VideoBubbleGallery() }
#endif

/// A message from the other person, when first seen, slides in from the left, from one bubble-width
/// away, growing from a small scale out of its bottom-leading corner on the shared spring; a retried
/// message does the same from the right. Only the drawing moves. With Reduce Motion it fades in
/// instead.
private struct PopIn: ViewModifier {
    let isRevealed: Bool
    let fromTrailing: Bool
    let scale: CGFloat
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let isWaiting = !isRevealed && !reduceMotion
        let anchor: UnitPoint = fromTrailing ? .bottomTrailing : .bottomLeading
        let side: CGFloat = fromTrailing ? 1 : -1
        let startScale: CGFloat = isWaiting ? scale : 1
        return content
            .visualEffect { content, proxy in
                content
                    .scaleEffect(startScale, anchor: anchor)
                    .offset(x: isWaiting ? side * proxy.size.width : 0)
            }
            .opacity(reduceMotion && !isRevealed ? 0 : 1)
            .animation(Motion.spring(reduceMotion: reduceMotion), value: isRevealed)
    }
}
#endif
