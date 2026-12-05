#if os(iOS)
import SwiftUI

/// What a stack of one pick's items (photos and videos, or files) looks like: the size of each
/// card, how each is turned and shifted in the pile, and what VoiceOver reads for it. The row
/// (`MessageRow`) draws the items themselves and `StackLayout` places them.
enum MessageStack {
    enum Metrics {
        /// The height of every photo or video card, folded or spread out, whatever its shape; its
        /// width follows its proportions. Files keep their own size.
        static let height: CGFloat = 136
        /// The widest a card gets: a panorama fits this width instead, shorter than the others.
        static let maxWidth: CGFloat = MediaContent.Metrics.maxWidth
        /// Cards past this many sit under the last of them, at its turn.
        static let shownCards = 3
        /// Room around a pile of photos for turned corners and shadows: a 260 pt card turned 6°
        /// rises about 13 pt at its corners. A file's picture already has room around its page.
        static let margin: CGFloat = 14
        /// The top card turns up to this much either way; a top file sits straight.
        static let topTurn: Double = 1
        /// Each card behind the top one, in order: how far it turns toward the open side (away from
        /// the sender), and how far it moves that way and up. Every card behind shows, so the pile
        /// always reads as a stack.
        static let turns: [Double] = [3, 6]
        static let steps: [CGSize] = [CGSize(width: 6, height: -3), CGSize(width: 12, height: -5)]
        /// How much each card's turn and step vary from the above, at most, either way, so no two
        /// stacks look the same.
        static let turnJitter: Double = 1
        static let stepJitter: CGFloat = 1
        /// How small a deleted item gets as it fades out, and a new one starts as it fades in.
        static let leavingScale: CGFloat = 0.6
    }

    /// A photo or video's card: the stack's height, as wide as its proportions make it, up to the
    /// widest a card gets.
    static func cardSize(for media: FileAttachment.Media) -> CGSize {
        let size = MediaContent.size(for: media)
        let ratio = size.width / size.height
        let width = min(Metrics.maxWidth, Metrics.height * ratio)
        return CGSize(width: width.rounded(), height: (width / ratio).rounded())
    }

    /// How the `index`th item of `items` sits in the folded pile. The top card is nearly straight
    /// (a file fully, so its name stays level); each one behind leans and steps out toward the open
    /// side by a set amount, varied a little by its seed. Cards past the shown ones take the last
    /// shown card's place, under it.
    static func place(of index: Int, in items: [ChatMessage]) -> (turn: Double, shift: CGSize) {
        let isFiles = items.first?.file?.media == nil
        let depth = min(index, Metrics.shownCards - 1)
        let seed = seed(items[depth].id)
        func jitter(_ slot: Int) -> Double { unit(seed, slot) * 2 - 1 }
        if depth == 0 { return (isFiles ? 0 : Metrics.topTurn * jitter(0), .zero) }
        // Away from the sender: left of the user's own, right of the other person's.
        let open: Double = items[0].isOutgoing ? -1 : 1
        let turn = open * (Metrics.turns[depth - 1] + Metrics.turnJitter * jitter(0))
        let step = Metrics.steps[depth - 1]
        let shift = CGSize(width: open * (step.width + Metrics.stepJitter * jitter(1)),
                           height: step.height + Metrics.stepJitter * jitter(2))
        return (turn, shift)
    }

    /// What VoiceOver reads for the stack: “4 photos”, “2 photos, 1 video”, “3 files”.
    static func spokenLabel(for items: [ChatMessage]) -> String {
        func count(_ n: Int, _ noun: String) -> String? { n == 0 ? nil : "\(n) \(noun)\(n == 1 ? "" : "s")" }
        let photos = items.filter { $0.file?.media?.kind == .photo }.count
        let videos = items.filter { $0.file?.media?.kind == .video }.count
        let files = items.count - photos - videos
        return [count(photos, "photo"), count(videos, "video"), count(files, "file")].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: Seeds

    /// A number from the message's id that stays the same between launches (unlike Swift's own
    /// hashing), so its card always sits the same way.
    private static func seed(_ id: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in id.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        return hash
    }

    /// The `slot`th number from 0 to 1 taken from the seed.
    private static func unit(_ seed: UInt64, _ slot: Int) -> Double {
        Double((seed >> UInt64(slot * 10)) & 1023) / 1023
    }
}

/// A card's turn and shift in the pile, taken from the same `spread` that `StackLayout` moves
/// it by: all of it piled (0), none spread out (1), and in proportion in between. Animating the one
/// number, rather than the angle and offset on their own, keeps a card's turn in step with how far
/// it has travelled, also when a spread or fold is interrupted halfway.
struct PileTilt: ViewModifier, Animatable {
    var spread: Double
    var turn: Double
    var shift: CGSize

    nonisolated var animatableData: Double {
        get { spread }
        set { spread = newValue }
    }

    func body(content: Content) -> some View {
        let folded = 1 - spread
        content
            .rotationEffect(.degrees(turn * folded))
            .offset(x: shift.width * folded, y: shift.height * folded)
    }
}

/// Places a pick's items, first to last, between two arrangements: piled on the first item
/// (`spread` 0) and side by side away from the sender's side (`spread` 1), the user's own running
/// right to left. In between, each item is part of the way from one place to the other, so the
/// same items slide out from under the first one and back. The first item is in the same place in
/// both, and the layout's size never changes with `spread`, so nothing around it moves.
///
/// A leaving item keeps its place but takes no room, so the ones after it close the gap while it
/// shrinks and fades.
///
/// Photos and videos are all one height, so the tallest sets the height. Files are as tall as the
/// top one, name included, folded or spread: a longer name further along draws past the bottom
/// once spread, over whatever is below, rather than the row growing as it spreads.
struct StackLayout: Layout {
    var spread: Double
    var isOutgoing: Bool
    /// Files line up at their pictures' tops; photos and videos on their middle line.
    var alignsTops: Bool
    var spacing: CGFloat
    /// Room all around, for a pile's turned corners and shadows.
    var margin: CGFloat

    var animatableData: Double {
        get { spread }
        set { spread = newValue }
    }

    /// Room beside an item for its badge, on the side away from its sender: not part of its card.
    struct BadgeRoom: LayoutValueKey { static let defaultValue: CGFloat = 0 }
    struct IsLeaving: LayoutValueKey { static let defaultValue = false }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let staying = subviews.filter { !$0[IsLeaving.self] }.map { $0.sizeThatFits(.unspecified) }
        let width = staying.map(\.width).reduce(0, +) + spacing * CGFloat(max(staying.count - 1, 0))
        let height = alignsTops ? staying.first?.height : staying.map(\.height).max()
        return CGSize(width: width + 2 * margin, height: (height ?? 0) + 2 * margin)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        // Side by side, from the sender's side.
        var cursor = isOutgoing ? bounds.maxX - margin : bounds.minX + margin
        let spreadX: [CGFloat] = subviews.indices.map { index in
            let width = sizes[index].width
            let x = isOutgoing ? cursor - width : cursor
            if !subviews[index][IsLeaving.self] {
                cursor += (isOutgoing ? -1 : 1) * (width + spacing)
            }
            return x
        }
        // Piled: each card's middle on the top card's, its badge's room beside it.
        let top = subviews.indices.first { !subviews[$0][IsLeaving.self] } ?? 0
        func cardMidX(_ index: Int, x: CGFloat) -> CGFloat {
            let room = subviews[index][BadgeRoom.self]
            let card = sizes[index].width - room
            return (isOutgoing ? x + room : x) + card / 2
        }
        let pileMidX = subviews.isEmpty ? bounds.midX : cardMidX(top, x: spreadX[top])
        let topCard = subviews.isEmpty ? 0 : sizes[top].width - subviews[top][BadgeRoom.self]
        for index in subviews.indices {
            let size = sizes[index]
            let room = subviews[index][BadgeRoom.self]
            let card = size.width - room
            // Centered on the top card, but a wider card behind it stops at the sender's edge and
            // peeks out only on the open side, rather than off the screen; a narrower one lines up
            // with the top card's open-side edge, so its step out still shows.
            let centered = pileMidX - card / 2 - (isOutgoing ? room : 0)
            let pileX: CGFloat = if card < topCard {
                isOutgoing ? pileMidX - topCard / 2 - room : pileMidX + topCard / 2 - card
            } else {
                isOutgoing ? min(centered, bounds.maxX - margin - size.width) : max(centered, bounds.minX + margin)
            }
            let x = pileX + (spreadX[index] - pileX) * spread
            let y = alignsTops ? bounds.minY + margin : bounds.midY - size.height / 2
            subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
        }
    }
}

#if DEBUG
/// Stacks of each kind, side by side: theirs waiting to be downloaded (a narrow portrait video among them), ours on this device with a
/// video among the photos, files, and one with an item that failed to send. Tapping a stack spreads
/// it out. The first row starts as one photo and becomes a stack as more of its pick arrive, the
/// way a late item joins one already on screen.
struct MessageStackGallery: View {
    @State private var fannedOut: String?
    @State private var growing = 1
    private static let date = Date(timeIntervalSince1970: 1_794_564_000)

    private static func photo(_ id: Int64, outgoing: Bool, width: CGFloat = 160, height: CGFloat = 120,
                              state: FileAttachment.State = .ready, video: Bool = false, failed: Bool = false) -> ChatMessage {
        let media = FileAttachment.Media(kind: video ? .video : .photo, preview: DemoMessages.photoPreview(width: width, height: height),
                                         aspectRatio: width / height, duration: video ? 42 : nil)
        return .stored(itemID: id, isOutgoing: outgoing, text: "", date: date, isFailed: failed,
                       file: FileAttachment(fileID: id, name: "IMG_\(id).jpg", size: 2_400_000,
                                            url: state == .ready ? DemoMessages.photoFile(name: "preview-photo.jpg") : nil,
                                            state: state, media: media))
    }

    private static func file(_ id: Int64, _ name: String, url: URL? = nil) -> ChatMessage {
        .stored(itemID: id, isOutgoing: true, text: "", date: date,
                file: FileAttachment(fileID: id, name: name, size: 184_000, url: url, state: .ready))
    }

    private let grown = [photo(1, outgoing: false), photo(2, outgoing: false, width: 90, height: 160),
                         photo(3, outgoing: false, width: 120, height: 120)]
    private let stacks: [[ChatMessage]] = [
        [photo(10, outgoing: false, state: .offered), photo(11, outgoing: false, width: 90, height: 160, state: .offered),
         photo(12, outgoing: false, width: 90, height: 160, state: .offered, video: true),
         photo(13, outgoing: false, state: .offered)],
        [photo(20, outgoing: true), photo(21, outgoing: true, width: 160, height: 90, video: true)],
        [file(30, "Trip plan.pdf", url: DemoMessages.pdfFile()), file(31, "Budget 2026.numbers"), file(32, "notes.txt")],
        [photo(40, outgoing: true), photo(41, outgoing: true, failed: true)],
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                row(Array(grown.prefix(growing)))
                ForEach(stacks, id: \.first!.id) { row($0) }
            }
            .padding(12)
        }
        .background(PreviewRoomColor())
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation(Motion.spring) { growing = growing % grown.count + 1 }
            }
        }
    }

    private func row(_ items: [ChatMessage]) -> some View {
        MessageRow(message: items[0], status: MessageStatusBadge.status(for: items[0]))
            .group(items, isFannedOut: fannedOut == items[0].id) { isOut in
                withAnimation(Motion.spring) { fannedOut = isOut ? items[0].id : nil }
            }
    }
}

#Preview("Stacks") { MessageStackGallery() }
#Preview("Stacks, dark, large text", traits: .darkLargeText()) { MessageStackGallery() }
#endif
#endif
