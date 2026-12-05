#if os(iOS)
import SwiftUI
import UIKit

/// One message in the conversation, of any kind: the container every message shares. It places the
/// message on its sender's side (the user's own on the right, the other person's on the left) and
/// does everything that doesn't depend on how the message looks; `MessageContent` draws what it
/// shows, and `MessageLook` gives its outline and whether a bubble fills it (`MessageBubble`).
///
/// - A badge beside it, on the side away from its sender, marks a message that failed to send (a
///   red exclamation mark) or a file that can't be on this device (a gray question mark); tapping
///   it explains, and offers Try Again for a failed one.
/// - Long-pressing lifts its outline and opens the native menu: Copy (text only), Share for a file
///   on this device, Retry for a failed message, and Delete.
/// - Tapping downloads a file waiting to be downloaded, plays or pauses a voice message, and opens
///   any other file on this device. Tapping a link in a text message opens it, through the
///   environment's `openURL`.
///
/// A message just sent here starts as the control it was sent from (the composer's field, or a
/// button): on its first frame its outline is drawn over the control, at its size and corners,
/// then curves into its own place along `SendMotion`, sliding sideways and rising together while
/// the outline eases to its own size. Its row has its final size from the start, so nothing around
/// it moves; only the drawing does. The contents are laid out once, at their final size: typed
/// text starts lined up with the field's and travels along; anything else fades in, clipped to the
/// outline.
///
/// A photo, video or file sits in a strip that runs across the conversation, with the other items
/// sent together in its pick, if any, piled under it as a stack. Tapping or long-pressing the stack
/// spreads it out: the same items slide out from under the first one (`StackLayout`), each then a
/// message of its own, with its own button, tap and menu; tapping anywhere else or scrolling it away
/// folds it back. One that comes to a message on its own already on screen turns it into a stack:
/// the item shrinks to its card and the new one grows in under it.
struct MessageRow: View {
    let message: ChatMessage
    var retry: () -> Void = {}
    var delete: () -> Void = {}
    var download: () -> Void = {}
    var open: () -> Void = {}
    /// The control it was sent from, while waiting to start from it.
    @State private var launchSource: LaunchSource?
    /// How long it waits before leaving, so messages sent together leave one after another.
    private let launchDelay: TimeInterval
    /// How far the message starts from its place, and how much bigger its outline starts.
    @State private var launch: Launch?
    /// Shown once its place has settled, at the field.
    @State private var isLaunched = false
    @State private var isMovedAcross = false
    @State private var isMovedUp = false
    /// On the slide's timing: a bubble from the field in its own shape.
    @State private var isShaped = false
    /// On the rise's: anything that grows (a file, a photo, big emoji) at its size, and faded in.
    @State private var isGrown = false
    /// Set once its shape has reached its own size, when the clip that kept the contents inside
    /// the growing shape comes off, so nothing drawn around it (a photo's shadow) stays cut away.
    @State private var hasLanded = false
    /// False while a message waits to be seen (one from the other person, or one just retried): it
    /// is drawn small and off to its own side, and pops into place when the list sets it to true.
    let isRevealed: Bool
    /// Whether it failed to send or can't be on this device, shown by a badge beside it.
    let status: MessageStatusBadge.Status?

    /// The items of one pick in this row, this message first; empty for a message on its own.
    private var pick: [ChatMessage] = []
    /// A stack spread out into a strip of its items.
    private var isFannedOut = false
    private var fan: (Bool) -> Void = { _ in }
    /// What the items of a stack do, each for itself.
    private var actions = StackItemActions()
    /// An item in a strip: the strip places it, rather than its sender's side.
    private var isInStrip = false
    /// A photo or video's size: its card's in a stack, folded or spread out, or its own alone.
    private var stripCard: CGSize?
    /// Folded into a pile: a file is drawn solid while it waits, and only the top one has its name.
    private var isCard = false
    private var showsDetails = true
    /// Items of the stack deleted from it, shrinking and fading before they go.
    @State private var leaving: Set<String> = []
    /// Where the strip is scrolled, so folding brings the pile back into view.
    @State private var stripPosition = ScrollPosition()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    /// A voice message's whole bubble is its button, so tapping one that is unavailable explains.
    @State private var isExplainingUnavailable = false

    init(message: ChatMessage, retry: @escaping () -> Void = {}, delete: @escaping () -> Void = {},
         download: @escaping () -> Void = {}, open: @escaping () -> Void = {}, isRevealed: Bool = true,
         status: MessageStatusBadge.Status? = nil, launchFrom source: LaunchSource? = nil,
         launchDelay: TimeInterval = 0) {
        self.message = message
        self.retry = retry
        self.delete = delete
        self.download = download
        self.open = open
        _launchSource = State(initialValue: source)
        self.launchDelay = launchDelay
        self.isRevealed = isRevealed
        self.status = status
    }

    /// Where the message starts relative to its place: how far away, how much bigger or smaller,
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
        /// How much smaller a message without a bubble starts, so its outline (a file's icon) is
        /// the control's size; and the point it grows from, its outline's middle. A bubble's own
        /// shape grows instead, so it starts at 1.
        var scale: CGFloat = 1
        var anchor: UnitPoint = .center
        /// Its shape eases to the message's on the slide's timing, as a bubble leaving the field
        /// shrinks; otherwise (growing out of a button) on the rise's.
        var shapesFirst = false

        /// The slide and shrink's timing, its bounce kept within `SendMotion.maxOvershoot` for
        /// the longest of the moves.
        var across: Animation {
            SendMotion.across(travel: max(abs(offset.width), abs(grow.width), abs(grow.height)))
        }
    }

    /// The same message in a row with the other items of its pick, as the list groups them.
    func group(_ items: [ChatMessage], isFannedOut: Bool, fan: @escaping (Bool) -> Void = { _ in },
               actions: StackItemActions = StackItemActions()) -> MessageRow {
        var row = self
        row.pick = items
        row.isFannedOut = isFannedOut
        row.fan = fan
        row.actions = actions
        return row
    }

    /// The same message as an item in a strip, at its card's size if it has one.
    fileprivate func inStrip(card: CGSize?, isCard: Bool, showsDetails: Bool) -> MessageRow {
        var row = self
        row.isInStrip = true
        row.stripCard = card
        row.isCard = isCard
        row.showsDetails = showsDetails
        return row
    }

    private var items: [ChatMessage] { pick.isEmpty ? [message] : pick }
    /// Shows a stack: two or more items of one pick.
    private var isStack: Bool { items.count > 1 }

    private enum Metrics {
        /// The space between items in a spread-out stack.
        static let stripSpacing: CGFloat = 10
        /// How far the strip reaches past the row on each side, out to the screen's edge.
        static let stripMargin: CGFloat = 12
        /// Room beside an item in the strip for its badge.
        static let stripBadgeRoom: CGFloat = 32
        /// Space kept on the other side, so long messages still read as one person's.
        static let oppositeInset: CGFloat = 48
        /// The widest a message gets, so lines stay readable on iPad and other wide screens.
        static let maxWidth = ReadableWidth.max
        /// How small a message from the other person starts when it pops in.
        static let popScale: CGFloat = 0.4
    }

    private var look: MessageLook { .for(message) }

    /// A row of a photo, video or file, which sits in a strip with the rest of its pick.
    private var isPickRow: Bool { !isInStrip && MessageGroups.kind(of: message) != nil }

    /// Its outline at rest.
    private var shape: MessageShape {
        MessageShape(grow: .zero, cornerRadius: look.cornerRadius, size: look.outlineSize)
    }

    /// What the long-press lifts: the outline, or for big emoji the emoji themselves, as the system
    /// fills the rest of the lifted shape with a plain backdrop.
    private var liftShape: AnyShape {
        MessageContent.isEmojiOnly(message) ? AnyShape(EmojiOutline(text: message.text)) : AnyShape(shape)
    }

    var body: some View {
        Group {
            if isPickRow {
                strip
            } else if isInStrip {
                container.overlay { badgeBesideOutline }
            } else {
                HStack(spacing: 0) {
                    if message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
                    WidthLimit(Metrics.maxWidth) { container }
                        // In the free space on the other side, so the message keeps its size and the
                        // list its row heights when a badge comes or goes.
                        .overlay { badgeBesideOutline }
                    if !message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
                }
            }
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: isFannedOut)
        .animation(Motion.spring(reduceMotion: reduceMotion), value: items.map(\.id))
    }

    /// The pick's items in a strip that scrolls sideways from the screen's edge to edge: piled on
    /// the first while folded, side by side once spread out, each a message of its own. The first
    /// stays on the sender's side, where it is on its own, and the others come out from under it away
    /// from that side: to the left of the user's own, to the right of the other person's. Each item
    /// keeps its card's size and stays on the pile's middle line (files on their pictures' top), and
    /// the strip is as tall as the pile, so the row never changes height.
    private var strip: some View {
        let isMedia = MessageGroups.kind(of: message) == .media
        let isFolded = isStack && !isFannedOut
        let staying = items.filter { !leaving.contains($0.id) }
        // Folded, the stack shows the badge of its first item that has one, beside the top card.
        let stackStatus = staying.lazy.compactMap(MessageStatusBadge.status(for:)).first
        let edge: Edge = message.isOutgoing ? .trailing : .leading
        return ScrollView(.horizontal) {
            StackLayout(spread: isFolded ? 0 : 1, isOutgoing: message.isOutgoing, alignsTops: !isMedia,
                        spacing: Metrics.stripSpacing, margin: isStack && isMedia ? MessageStack.Metrics.margin : 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    stripEntry(item, index: index, isFolded: isFolded,
                               status: isFolded ? (item.id == staying.first?.id ? stackStatus : nil)
                                   : MessageStatusBadge.status(for: item))
                }
            }
            // Folded, the stack is one button that spreads it out; spread, each item is its own.
            .accessibilityElement(children: isFolded ? .ignore : .contain)
            .accessibilityLabel(isFolded ? stackLabel : "")
            .accessibilityValue(isFolded && stackStatus != nil ? "Not sent" : "")
            .accessibilityHint(isFolded ? "Shows each one" : "")
            .accessibilityAddTraits(isFolded ? .isButton : [])
            .accessibilityAction(.default) { if isFolded { fan(true) } }
        }
        .fixedSize(horizontal: false, vertical: true)
        .scrollDisabled(isFolded || !isStack)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .contentMargins(.horizontal, Metrics.stripMargin, for: .scrollContent)
        .padding(.horizontal, -Metrics.stripMargin)
        // On the sender's side, at the first item, however long the strip gets.
        .defaultScrollAnchor(UnitPoint(x: edge == .trailing ? 1 : 0, y: 0.5), for: .alignment)
        .defaultScrollAnchor(UnitPoint(x: edge == .trailing ? 1 : 0, y: 0.5), for: .initialOffset)
        .defaultScrollAnchor(UnitPoint(x: edge == .trailing ? 1 : 0, y: 0.5), for: .sizeChanges)
        .scrollPosition($stripPosition)
        // An item whose delete didn't go through comes back: it is no longer leaving.
        .onChange(of: items.map(\.id)) { _, ids in leaving.formIntersection(ids) }
        .onChange(of: isFannedOut) { _, isOut in
            guard !isOut else { return }
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) { stripPosition.scrollTo(edge: edge) }
        }
        .accessibilityAction(.escape) { fan(false) }
    }

    /// One item of the strip: turned and shifted into the pile while folded, where only a tap or
    /// long-press anywhere on it does anything (spreading the stack out), and itself once spread.
    private func stripEntry(_ item: ChatMessage, index: Int, isFolded: Bool,
                            status: MessageStatusBadge.Status?) -> some View {
        let place = MessageStack.place(of: index, in: items)
        let isLeaving = leaving.contains(item.id)
        let room = status == nil ? 0 : Metrics.stripBadgeRoom
        return MessageRow(message: item, retry: isStack ? { actions.retry(item) } : retry,
                          delete: isStack ? { leave(item) } : delete,
                          download: isStack ? { actions.download(item) } : download,
                          open: isStack ? { actions.open(item) } : open,
                          isRevealed: isRevealed, status: status,
                          launchFrom: index == 0 ? launchSource : nil, launchDelay: launchDelay)
            .inStrip(card: item.file?.media.map { isStack ? MessageStack.cardSize(for: $0) : MediaContent.size(for: $0) },
                     isCard: isFolded, showsDetails: !isFolded || index == 0)
            .modifier(PileTilt(spread: isFolded ? 0 : 1, turn: place.turn, shift: place.shift))
            .scaleEffect(isLeaving && !reduceMotion ? MessageStack.Metrics.leavingScale : 1)
            .opacity(isLeaving ? 0 : 1)
            .padding(item.isOutgoing ? .leading : .trailing, room)
            .allowsHitTesting(!isFolded)
            .environment(\.isInFoldedStack, isFolded)
            // Folded, any press on a card spreads the stack out, its button and badge included,
            // with nothing pressed looking any different.
            .overlay {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { fan(true) }
                    .onLongPressGesture(minimumDuration: 0.35) { fan(true) }
                    .allowsHitTesting(isFolded)
            }
            .layoutValue(key: StackLayout.BadgeRoom.self, value: room)
            .layoutValue(key: StackLayout.IsLeaving.self, value: isLeaving)
            .zIndex(Double(-index))
            // One that joins grows in, and one deleted elsewhere shrinks out; one deleted here has
            // already shrunk and faded (`leave`).
            .transition(reduceMotion ? .opacity : .scale(scale: MessageStack.Metrics.leavingScale).combined(with: .opacity))
    }

    /// Deletes an item of the stack: once its menu has closed, it shrinks and fades while the
    /// others close the gap, then it is deleted.
    private func leave(_ item: ChatMessage) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.menuClose) {
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                _ = leaving.insert(item.id)
            } completion: {
                actions.delete(item)
            }
        }
    }

    /// About how long the long-press menu takes to close over an item in a strip: its preview
    /// covers the item until then, so anything started sooner plays out of sight.
    static let menuClose: TimeInterval = 0.6

    /// The badge beside the message's outline: the whole message, or a file's icon rather than its
    /// wider name.
    private var badgeBesideOutline: some View {
        GeometryReader { geometry in
            let outline = look.outline(in: CGRect(origin: .zero, size: geometry.size))
            Color.clear
                .frame(width: outline.width, height: outline.height)
                .overlay(alignment: message.isOutgoing ? .leading : .trailing) { statusBadge }
                .position(x: outline.midX, y: outline.midY)
        }
    }

    /// Beside its outline, level with its middle, when the message needs attention.
    private var statusBadge: some View {
        ZStack {
            if let status {
                MessageStatusBadge(status: status, message: message, retry: retry, delete: deleteMessage)
                    .transition(.opacity)
            }
        }
        .alignmentGuide(message.isOutgoing ? .leading : .trailing) { dimensions in
            message.isOutgoing ? dimensions.width + MessageStatusBadge.gap : -MessageStatusBadge.gap
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: status)
    }

    private func deleteMessage() {
        if VoicePlayer.shared.messageID == message.id { VoicePlayer.shared.stop() }
        delete()
    }

    /// The message's contents in its look, as they are drawn while it launches: its outline
    /// starts at the size and corners of the control it was sent from.
    private var surface: some View {
        let atField = launch != nil
        // A bubble from the field shrinks into shape first; anything growing from a button does
        // so as it rises.
        let isResized = launch?.shapesFirst == true ? isShaped : isGrown
        let launchShape = MessageShape(grow: atField && !isResized ? launch!.grow : .zero,
                                       cornerRadius: atField && !isResized ? launch!.cornerRadius : look.cornerRadius,
                                       size: look.outlineSize)
        let textShift: CGSize = atField && !isResized ? launch!.textShift : .zero
        let contentOpacity: Double = launch?.fadesIn == true && !isGrown ? 0 : 1
        return contents
            // A message whose outline is only part of it (a file) puts its menu on that part itself,
            // so only its picture lifts and its name stays in place.
            .environment(\.messageMenu, look.outlineSize == nil ? nil : MessageMenuItems { AnyView(menuItems) })
            .offset(textShift)
            .opacity(contentOpacity)
            .modifier(MessageBubble(bubble: look.bubble, isOutgoing: message.isOutgoing, shape: launchShape))
            // A message without a bubble is itself what leaves the control: it starts at the
            // control's size and grows into place as it rises.
            .scaleEffect(atField && !isGrown ? launch!.scale : 1, anchor: launch?.anchor ?? .center)
            // Contents larger than the source it starts from stay inside the growing outline.
            .modifier(LaunchClip(shape: launch?.clips == true && !hasLanded ? launchShape : nil))
    }

    /// What the message shows.
    private var contents: some View {
        MessageContent(message: message, download: download, isCard: isCard, showsDetails: showsDetails,
                       cardSize: stripCard)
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
        Button("Delete", systemImage: "trash", role: .destructive, action: deleteMessage)
    }

    private var stackLabel: String {
        let label = MessageStack.spokenLabel(for: items)
        return message.isOutgoing ? "You: \(label)" : label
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

    /// The message with everything shared by every kind: where it starts from when sent, how it pops
    /// in, its long-press menu and lift, its tap and what VoiceOver reads.
    private var container: some View {
        let launchOffset: CGSize = launch.map {
            CGSize(width: isMovedAcross ? 0 : $0.offset.width, height: isMovedUp ? 0 : $0.offset.height)
        } ?? .zero
        let launchOpacity: Double = launchSource != nil && !isLaunched ? 0 : 1
        return surface
            .modifier(LaunchMeasure(isMeasuring: launchSource != nil && !isLaunched, measured: place))
            .offset(x: launchOffset.width)
            .animation(launch?.across ?? SendMotion.across, value: isMovedAcross)
            // Its own effect rather than a second offset, which joins the first and would take the
            // sideways timing with it.
            .modifier(VerticalShift(y: launchOffset.height))
            .animation(SendMotion.up, value: isMovedUp)
            // Hidden for the few frames until its place in the list settles.
            .opacity(launchOpacity)
            .modifier(PopIn(isRevealed: isRevealed, fromTrailing: message.isOutgoing, scale: Metrics.popScale,
                            reduceMotion: reduceMotion))
            .contentShape(.interaction, shape)
            .onTapGesture(perform: activate)
            .modifier(MessageMenu(isOnOutline: look.outlineSize == nil, shape: liftShape) { menuItems })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(spokenValue)
            .accessibilityAddTraits(isButton ? .isButton : [])
            .accessibilityHint(spokenHint)
            // What a tap does, rather than a tap in the message's middle, which on a voice message
            // is its waveform and would play from halfway.
            .accessibilityAction(.default, activate)
            // The message is read as one element, so its links are offered as actions.
            .accessibilityActions {
                let links = MessageContent.links(in: message)
                ForEach(links, id: \.range) { link in
                    Button("Open \(link.spokenName(in: message.text))") { openURL(link.url) }
                }
                // A preview whose page isn't a link in the text is opened by its card alone.
                if let target = MessageContent.previewTarget(of: message), !links.contains(where: { $0.url == target }) {
                    Button("Open \(MessageLinks.siteName(of: target))") { openURL(target) }
                }
            }
            .unavailableAlert(isPresented: $isExplainingUnavailable, noun: message.file?.noun ?? "file")
    }

    /// Downloads a file waiting to be downloaded, plays or pauses a voice message in place,
    /// and opens any other file on this device. An unavailable voice message explains why, as its
    /// button is the whole bubble; other unavailable items explain from their glass button only.
    private func activate() {
        guard let file = message.file else { return }
        if file.state == .unavailable {
            if file.voice != nil { isExplainingUnavailable = true }
        } else if file.state == .offered {
            download()
        } else if file.voice != nil {
            if file.canOpen, let url = file.url { VoicePlayer.shared.toggle(message.id, url: url) }
        } else if file.canOpen {
            open()
        }
    }

    private var isPlayingVoice: Bool {
        message.file?.voice != nil && VoicePlayer.shared.messageID == message.id && VoicePlayer.shared.isPlaying
    }

    private var spokenContent: String {
        guard let file = message.file else {
            guard let preview = message.linkPreview, !preview.title.isEmpty,
                  MessageContent.previewTarget(of: message) != nil else { return message.text }
            return "\(message.text), link preview, \(preview.title)"
        }
        if let voice = file.voice { return "Voice message, \(MessagePills.length(voice.duration))" }
        if let media = file.media {
            guard media.kind == .video else { return "Photo" }
            return "Video, \(MessagePills.length(media.duration ?? 0))"
        }
        return "File, \(file.name), \(FileContent.sizeText(file.size))"
    }

    private var fileNoun: String { message.file?.noun ?? "file" }

    private var fileStateDescription: String {
        switch message.file?.state {
        case .downloading: "Downloading"
        // Media shows its size only while it waits, so it is read then; a file's name and size
        // are in its label.
        case .offered: message.file?.media == nil && message.file?.voice == nil ? "Not downloaded"
            : "Not downloaded, \(FileContent.sizeText(message.file?.size ?? 0))"
        case .unavailable: "Unavailable"
        case .ready, nil: ""
        }
    }

    /// Places the message over its source, then lets it go along `SendMotion`: into its shape and
    /// sideways, and up on a slower-starting spring, so the path curves.
    ///
    /// The list settles a new row over a frame or two (it first lays it out before keeping its
    /// end in view), so the start is measured again on every change until then; a first attempt
    /// that trusted the first measurement started about 42 points below the field.
    private func place(at frame: CGRect) {
        guard let source = launchSource else { return }
        let contents = source.contents
        let alignedInsets: EdgeInsets? = if case .aligned(let insets) = contents { insets } else { nil }
        let isFirst = launch == nil
        // The measured frame includes the offset already applied; take it out, or each
        // correction would move what is measured next and never settle.
        let whole = frame.offsetBy(dx: -(launch?.offset.width ?? 0), dy: -(launch?.offset.height ?? 0))
        // Big emoji sent from the field start as the emoji typed there, at the field's text size.
        if MessageContent.isEmojiOnly(message), let alignedInsets {
            placeEmoji(whole, from: source, insets: alignedInsets, isFirst: isFirst)
            return
        }
        // A file has no bubble to start in the control's shape: it grows out of it instead.
        if look.outlineSize != nil || MessageContent.isEmojiOnly(message) {
            placeWithoutBubble(whole, from: source, isFirst: launch == nil)
            return
        }
        let heightChange = source.frame.height - whole.height
        let next = Launch(offset: CGSize(width: source.frame.minX - whole.minX, height: source.frame.minY - whole.minY),
                          // Text is never shorter than its bubble: a long message is taller than the field
                          // (which stops growing and scrolls), and its text would stick out of the shape.
                          // The extra height hangs below the field, behind the composer or keyboard.
                          // Faded-in contents are clipped, so the shape starts exactly the source's size.
                          grow: CGSize(width: source.frame.width - whole.width,
                                       height: alignedInsets == nil ? heightChange : max(0, heightChange)),
                          cornerRadius: source.cornerRadius,
                          textShift: alignedInsets.map { source in
                              let own = look.bubble?.insets ?? EdgeInsets()
                              return CGSize(width: source.leading - own.leading, height: source.top - own.top)
                          } ?? .zero,
                          fadesIn: contents == .fadeIn,
                          clips: alignedInsets == nil,
                          shapesFirst: alignedInsets != nil)
        settle(next, isFirst: isFirst)
    }

    /// Big emoji start exactly where the same emoji sat in the field, shrunk to its text size, and
    /// grow to their own size on the way up, the way a text message's words travel from the field
    /// with it. Nothing fades and no shape is drawn: they are the message.
    private func placeEmoji(_ frame: CGRect, from source: LaunchSource, insets: EdgeInsets, isFirst: Bool) {
        // One line of the field's text over one line of the emoji, which is how much smaller they
        // are there, at any text size.
        let fieldLine = UIFont.preferredFont(forTextStyle: .body).lineHeight
        let scale = min(fieldLine / max(frame.height, 1), 1)
        let next = Launch(offset: CGSize(width: source.frame.minX + insets.leading - frame.minX,
                                         height: source.frame.minY + insets.top - frame.minY),
                          grow: .zero, cornerRadius: look.cornerRadius, textShift: .zero,
                          fadesIn: false, clips: false, scale: scale, anchor: .topLeading)
        settle(next, isFirst: isFirst)
    }

    /// A message without a bubble (a file, big emoji) starts as itself, shrunk so its outline (the icon) is
    /// the control's height, centered on the control, and fades in as it grows and rises; nothing
    /// is drawn in the control's shape.
    private func placeWithoutBubble(_ frame: CGRect, from source: LaunchSource, isFirst: Bool) {
        let outline = look.outline(in: frame)
        let scale = min(source.frame.height / outline.height, 1)
        let next = Launch(offset: CGSize(width: source.frame.midX - outline.midX, height: source.frame.midY - outline.midY),
                          grow: .zero, cornerRadius: look.cornerRadius, textShift: .zero,
                          fadesIn: true, clips: false, scale: scale,
                          anchor: UnitPoint(x: (outline.midX - frame.minX) / max(frame.width, 1),
                                            y: (outline.midY - frame.minY) / max(frame.height, 1)))
        settle(next, isFirst: isFirst)
    }

    /// Keeps the latest start while the row settles, and lets the message go once, after the first.
    private func settle(_ next: Launch, isFirst: Bool) {
        // Rounding leaves tiny differences; reacting to them would update forever.
        if let launch, abs(launch.offset.width - next.offset.width) < 0.5,
           abs(launch.offset.height - next.offset.height) < 0.5 { return }
        launch = next
        guard isFirst else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + SendMotion.settleDelay + launchDelay) {
            isLaunched = true
            DispatchQueue.main.async {
                launchSource = nil
                // Into shape and across to its side, and up at the same time on its own, slower
                // starting timing, so the path curves.
                withAnimation(launch?.across ?? SendMotion.across) {
                    isMovedAcross = true
                    isShaped = true
                }
                withAnimation(SendMotion.up) {
                    isMovedUp = true
                    isGrown = true
                } completion: { hasLanded = true }
            }
        }
    }
}

/// The long-press menu on a message: on the whole message, lifting its outline, or (for a message
/// whose outline is only part of it) left to the content, which puts it on that part.
private struct MessageMenu<Items: View>: ViewModifier {
    let isOnOutline: Bool
    let shape: AnyShape
    @ViewBuilder let items: () -> Items

    func body(content: Content) -> some View {
        if isOnOutline {
            content
                .contentShape(.contextMenuPreview, shape)
                .contextMenu { items() }
        } else {
            content
        }
    }
}

/// What each item of a stack does, for itself, once the stack is spread out.
struct StackItemActions {
    var retry: (ChatMessage) -> Void = { _ in }
    var delete: (ChatMessage) -> Void = { _ in }
    var download: (ChatMessage) -> Void = { _ in }
    var open: (ChatMessage) -> Void = { _ in }
}

/// Clips a launching message whose contents fade in to its growing outline; leaves every other
/// message as it is.
private struct LaunchClip: ViewModifier {
    let shape: MessageShape?

    func body(content: Content) -> some View {
        if let shape {
            content.mask { shape.fill() }
        } else {
            content
        }
    }
}

/// Reports the message's frame on screen once, only while it is waiting to start from the field.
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
        ScrollView {
            VStack(spacing: 8) {
                MessageRow(message: .stored(itemID: 1, isOutgoing: false, text: "Hey! Are we still on for tonight?", date: previewDate))
                MessageRow(message: .stored(itemID: 2, isOutgoing: true, text: "Yes 🙌", date: previewDate))
                // Emoji-only: one to three show big, one made of several parts counts as one, and a
                // fourth turns them back into ordinary text.
                MessageRow(message: .stored(itemID: 11, isOutgoing: true, text: "🎉", date: previewDate))
                MessageRow(message: .stored(itemID: 13, isOutgoing: true, text: "👍👍👍", date: previewDate))
                MessageRow(message: .stored(itemID: 12, isOutgoing: false, text: "😂😂", date: previewDate))
                MessageRow(message: .stored(itemID: 14, isOutgoing: false, text: "👨‍👩‍👧", date: previewDate))
                MessageRow(message: .stored(itemID: 15, isOutgoing: false, text: "🍋🌿🪐🦊", date: previewDate))
                MessageRow(message: .stored(itemID: 3, isOutgoing: true, text: "This one has a lot more to say, so it wraps onto several lines and keeps some space on the left.", date: previewDate))
                // Link previews: a card under the text, with and without a picture.
                MessageRow(message: .stored(itemID: 18, isOutgoing: false, text: "Look at this place: https://tables.example.com/terrace", date: previewDate,
                                            linkPreview: LinkPreview(address: "https://tables.example.com/terrace", title: "The Terrace — dinner by the lake",
                                                                     image: DemoMessages.photoPreview(width: 240, height: 126), aspectRatio: 240.0 / 126)))
                MessageRow(message: .stored(itemID: 19, isOutgoing: true, text: "example.com/menu", date: previewDate,
                                            linkPreview: LinkPreview(address: "https://example.com/menu", title: "Menu")))
                MessageRow(message: .stored(itemID: 20, isOutgoing: true, text: "Or this one, it has the longest name of any restaurant I have ever seen https://www.example.org/a", date: previewDate,
                                            linkPreview: LinkPreview(address: "https://www.example.org/a", title: "The Old Harbour Smokehouse, Oyster Bar and Seasonal Kitchen at the End of the Pier, Open Every Day",
                                                                     image: DemoMessages.photoPreview(width: 120, height: 120), aspectRatio: 1)))
                // Links: underlined in the text's own color, on either side.
                MessageRow(message: .stored(itemID: 16, isOutgoing: false, text: "The menu is on example.com/menu, or write to hello@example.com", date: previewDate))
                MessageRow(message: .stored(itemID: 17, isOutgoing: true, text: "Booked: https://tables.example.com/booking/8f2c41d7?guests=2&time=20:00. See you there!", date: previewDate))
                MessageRow(message: .stored(itemID: 4, isOutgoing: true, text: "This one didn't send", date: previewDate, isFailed: true),
                              status: .failed)
                MessageRow(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "Trip plan.pdf", size: 2_400_000, state: .ready)))
                MessageRow(message: .stored(itemID: 6, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "Budget 2026.numbers", size: 184_000, state: .ready)))
                MessageRow(message: .stored(itemID: 7, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "Photos from the weekend with a long name.zip", size: 640_000_000, state: .offered)))
                MessageRow(message: .stored(itemID: 8, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "notes.txt", size: 1_200, state: .downloading)))
                MessageRow(message: .stored(itemID: 9, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 5, name: "Old invoice.pdf", size: 96_000, state: .unavailable)))
                MessageRow(message: .stored(itemID: 10, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 6, name: "Slides.key", size: 18_500_000, state: .ready)), status: .failed)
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
                MessageRow(message: .stored(itemID: 1, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "IMG_1.jpg", size: 2_400_000, state: .offered, media: media)))
                MessageRow(message: .stored(itemID: 2, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "IMG_2.jpg", size: 420_000, state: .downloading, media: media)))
                MessageRow(message: .stored(itemID: 6, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 6, name: "IMG_6.jpg", size: 420_000, state: .unavailable, media: media)))
                MessageRow(message: .stored(itemID: 3, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "IMG_3.jpg", size: 420_000,
                                                                    url: DemoMessages.photoFile(name: "preview-photo.jpg"),
                                                                    state: .ready, media: media)))
                MessageRow(message: .stored(itemID: 4, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "IMG_4.jpg", size: 380_000, state: .ready, media: tall)))
                MessageRow(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 5, name: "IMG_5.jpg", size: 410_000,
                                                                    url: DemoMessages.photoFile(name: "preview-photo.jpg"),
                                                                    state: .ready, media: media)), status: .failed)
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
                MessageRow(message: .stored(itemID: 1, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 1, name: "VID_1.mp4", size: 24_000_000, state: .offered, media: wide)))
                MessageRow(message: .stored(itemID: 2, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 2, name: "VID_2.mp4", size: 6_400_000, state: .downloading, media: wide)))
                MessageRow(message: .stored(itemID: 6, isOutgoing: false, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 6, name: "VID_6.mp4", size: 6_400_000, state: .unavailable, media: wide)))
                MessageRow(message: .stored(itemID: 3, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 3, name: "VID_3.mp4", size: 6_400_000,
                                                                    url: DemoMessages.photoFile(name: "preview-video.jpg"),
                                                                    state: .ready, media: wide)))
                MessageRow(message: .stored(itemID: 4, isOutgoing: true, text: "", date: previewDate,
                                               file: FileAttachment(fileID: 4, name: "VID_4.mp4", size: 9_100_000,
                                                                    url: DemoMessages.photoFile(name: "preview-video.jpg"),
                                                                    state: .ready, media: tall)))
                MessageRow(message: .stored(itemID: 5, isOutgoing: true, text: "", date: previewDate, isFailed: true,
                                               file: FileAttachment(fileID: 5, name: "VID_5.mp4", size: 5_800_000, state: .ready, media: wide)), status: .failed)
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
