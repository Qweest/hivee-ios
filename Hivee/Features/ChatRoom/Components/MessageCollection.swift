#if os(iOS)
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// A connected room's conversation: a UIKit collection view with the bottom bar (composer or
/// footer) pinned to the keyboard, so the list, the bar and the keyboard move together, including
/// while the keyboard is dragged away. Each row hosts the SwiftUI `MessageRow`. Rows are
/// measured once and stacked at exact positions, so the content size changes only when messages
/// do; scrolling to the end, following the bar and closing a deleted message's gap are all done
/// in the layout pass, where nothing can lag a frame behind.
struct MessageCollection<Bar: View>: UIViewControllerRepresentable {
    let messages: [ChatMessage]
    let newMessageCount: Int
    /// A reload is on its way: the list waits for it before opening, so it lands on what is new.
    var isOutdated = false
    /// The other person has deleted the room: "Left the room" ends the conversation.
    var hasLeft = false
    var retry: (ChatMessage) -> Void = { _ in }
    var delete: (ChatMessage) -> Void = { _ in }
    /// Downloads a file the other person sent.
    var download: (ChatMessage) -> Void = { _ in }
    /// Opens a file that is on this device.
    var open: (ChatMessage) -> Void = { _ in }
    /// Opens a link tapped in a message's text.
    var openLink: (URL) -> Void = { _ in }
    /// Messages from the other person seen for the first time, as they pop in.
    var seen: ([ChatMessage]) -> Void = { _ in }
    var launch: SendLaunch?
    let bar: Bar

    func makeUIViewController(context: Context) -> MessageCollectionController {
        MessageCollectionController()
    }

    func updateUIViewController(_ controller: MessageCollectionController, context: Context) {
        controller.update(messages: messages, newMessageCount: newMessageCount, isOutdated: isOutdated, hasLeft: hasLeft, launch: launch,
                          retry: retry, delete: delete, download: download, open: open, openLink: openLink, seen: seen, bar: AnyView(bar),
                          reduceMotion: context.environment.accessibilityReduceMotion,
                          textSize: context.environment.dynamicTypeSize)
    }
}

final class MessageCollectionController: UIViewController, UICollectionViewDelegate {
    private var collection: UICollectionView!
    private var dataSource: UICollectionViewDiffableDataSource<Int, String>!
    private let barHost = UIHostingController(rootView: AnyView(EmptyView()))
    /// Every message shown, by id.
    private var messages: [String: ChatMessage] = [:]
    /// The rows, each named after its first message: one message, or the items of one pick shown
    /// as a stack.
    private var rows: [String: [ChatMessage]] = [:]
    /// The messages shown, oldest first.
    private var shown: [ChatMessage] = []
    private var order: [String] = []
    /// The names the list knows rows by, for stacks whose first item was deleted: such a row is
    /// now called after its next item everywhere else, but to the list it is the same row, which
    /// changes in place rather than being taken out and put back. By the row's current id.
    private var names: [String: String] = [:]
    /// The same the other way round: the row's current id by the name the list knows it by.
    private var named: [String: String] = [:]
    /// Stacks spread out into a strip of their items.
    private var fannedOut: Set<String> = []
    private var newMessageCount = 0
    private var isOutdated = false
    private var launch: SendLaunch?
    private var retry: (ChatMessage) -> Void = { _ in }
    private var delete: (ChatMessage) -> Void = { _ in }
    private var download: (ChatMessage) -> Void = { _ in }
    private var open: (ChatMessage) -> Void = { _ in }
    private var openLink: (URL) -> Void = { _ in }
    private var seen: ([ChatMessage]) -> Void = { _ in }
    private var reduceMotion = false
    /// Messages not seen yet: every row with something from the other person still unread, however
    /// it got here (there when the room opened, arrived while it was open, or brought in by a
    /// reload), or a copy just sent in place of a retried message.
    /// Each is drawn waiting and pops into place once it has come into view above the bar; the
    /// list decides, so a row recreated while scrolling never pops in twice.
    private var waiting: Set<String> = []
    /// Items from the other person still unread in a row already drawn, such as one that joined a
    /// stack on screen: seen once the row is on screen.
    private var joinedUnseen: Set<String> = []
    /// Messages drawn in place. A waiting message joins once it starts popping in.
    private var revealed: Set<String> = []
    /// Rows seen whose pop-in has yet to start: rows seen together pop in one after another, so the
    /// later ones wait their turn. Until then they are left as they are, whatever updates arrive
    /// (being seen marks them read, which would otherwise draw them all in place at once).
    private var revealing: Set<String> = []
    /// A message was just retried: the copy sent in its place pops in like a message from the other
    /// person, from the right, since no control on screen sent it.
    private var popsRetried = false
    /// When the next pop-in may start, so rows that come into view together pop in one by one.
    private var nextReveal: TimeInterval = 0
    /// Whether the list has had its first messages, even none.
    private var hasOpened = false
    /// The first message that was unread when the room opened: the "New" pill sits right above it
    /// for the rest of the visit.
    private var firstUnread: String?
    /// The other person has deleted the room; the "Left the room" pill closes the conversation.
    private var hasLeft = false
    /// Pills that have faded in once; recreated while scrolling, they are simply there.
    private var shownPills: Set<String> = []
    /// Time headers that came with a new message during the visit (a new day, or after a pause),
    /// rather than being there when the room opened: only these fade in.
    private var freshDays: Set<String> = []
    /// The time of the message each time header heads, which the header shows.
    private var dayDates: [String: Date] = [:]
    /// Row ids of the room's own notes, which are not messages.
    private static let newPill = "system-new"
    private static let leftPill = "system-left"
    private var pending: (messages: [ChatMessage], newMessageCount: Int)?
    /// Whether the list has landed yet, which it does once it first has messages and its size:
    /// at the first unread message, or at the end.
    private var hasLanded = false
    /// A list still waiting for its reload has waited `Metrics.longestWait`: it opens without it.
    private var hasWaitedEnough = false
    /// The longest wait is being timed; it is timed once, from when the list is first hidden.
    private var isWaitTimed = false
    private var waitsForReload: Bool { isOutdated && !hasWaitedEnough }
    /// The insets have been set from the header and the bar at least once.
    private var hasInsets = false
    private var lastWidth: CGFloat = 0
    /// Whether the list keeps its end in view when the bar or keyboard moves. Scrolling by hand
    /// turns it on or off depending on where it stops.
    private var followsEnd = true
    /// The keyboard is being dragged down with the list: the finger, not the bar, decides where
    /// the conversation is, until the keyboard has finished moving.
    private var dragsKeyboard = false
    private var dragStartedAtEnd = false
    /// The keyboard is on its way up or down, as when it comes back after a long-press menu.
    private var keyboardMoves = false
    /// The keyboard went down without being dragged away and hasn't come back: a long-press menu
    /// may have put it away, and then it returns as the menu closes.
    private var keyboardMayReturn = false
    /// What waits for the keyboard to finish moving (`afterKeyboard`), in the order it came.
    private var keyboardWaits: [(id: UUID, action: () -> Void)] = []
    /// An animated scroll to the end is running (after a send or an arrival).
    private var scrollsToEnd = false
    /// A scroll to a message just sent is waiting for it to start rising. Until then, the bar
    /// shrinking back to one line moves the list along with it rather than snapping it to the end,
    /// which would leave the waiting scroll nothing to animate.
    private var waitsToScrollToEnd = false
    private let stack = MessageStackLayout()
    /// Measured row heights by message, its text and the space above it, at one width. Rows are
    /// measured once and placed exactly, so the content size never changes under the list on its
    /// own: self-sizing cells re-estimated rows during updates and the list jumped.
    private var heights: [String: CGFloat] = [:]
    private var heightsWidth: CGFloat = 0
    private var heightsTextSize: DynamicTypeSize?
    /// Rows kept at their previous height for a moment after their message grew, so the list can
    /// then move to the new height in one animation (`grow`).
    private var heldHeights: [String: CGFloat] = [:]
    /// The room's text size, from SwiftUI. Rows are measured with it: the sizer is not in the view
    /// hierarchy and would otherwise measure at the system size, so a text size set on the room
    /// (as in previews) made rows too short for their bubbles, and they overlapped.
    private var textSize = DynamicTypeSize.large
    /// The bar as given, before the side safe areas are handed to it.
    private var bar = AnyView(EmptyView())
    private let sizer = UIHostingController(rootView: AnyView(EmptyView()))

    private enum Metrics {
        static let margin: CGFloat = 12
        static let sameSenderSpacing: CGFloat = 1
        /// The same sender again after a pause: more than a quick follow-up, less than a reply.
        static let pauseSpacing: CGFloat = 6
        /// Next to a message without a bubble (a photo, video, file, stack or big emoji) from the
        /// same sender: it has no edge of its own, and a file's name and size end it, so it needs
        /// more room than a bubble to read as separate.
        static let unboxedSpacing: CGFloat = 10
        /// How long after the previous message a follow-up from the same sender still counts as
        /// part of the same burst.
        static let burst: TimeInterval = 60
        static let newSenderSpacing: CGFloat = 12
        static let nearEnd: CGFloat = 80
        static let removalScale: CGFloat = 0.4
        /// The gap between bubbles leaving together when the room is cleared, bottom one first.
        static let clearStagger: TimeInterval = 0.03
        /// How long the room's notes take to fade when the room is cleared.
        static let clearFade: TimeInterval = 0.25
        /// How long the long-press menu takes to close.
        static let menuClose: TimeInterval = 0.35
        /// The longest a row waits for the keyboard to finish moving before it leaves.
        static let keyboardWait: TimeInterval = 0.6
        /// How long a row gives a keyboard that may be coming back to start moving.
        static let keyboardGrace: TimeInterval = 0.25
        /// The gap between pop-ins of rows that come into view together.
        static let revealStagger: TimeInterval = 0.04
        /// How far above the bar the first unread message sits when the room opens, so a little
        /// of what follows it shows too.
        static let unreadLead: CGFloat = 100
        /// How long a list that waited for its messages takes to fade in where it landed.
        static let landFade: TimeInterval = 0.2
        /// The longest a list stays hidden waiting for its messages before it opens with what it has.
        static let longestWait: TimeInterval = 1
        /// The height of the frame each row is placed at the top of: any fixed height.
        static let growthFrame: CGFloat = 1000
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        stack.height = { [unowned self] index, width in height(at: index, width: width) }
        stack.raisedIndex = { [unowned self] in fannedOut.first.flatMap { order.firstIndex(of: $0) } }
        stack.sideInsets = { [unowned self] in view.safeAreaInsets }
        collection = UICollectionView(frame: view.bounds, collectionViewLayout: stack)
        collection.backgroundColor = .clear
        collection.contentInsetAdjustmentBehavior = .never
        // The insets set below already include the header and the bar; letting the scroll view add
        // the safe area to its indicator as well shortened the scroll bar's track at both ends.
        collection.automaticallyAdjustsScrollIndicatorInsets = false
        // Tapping the status bar would jump to the oldest loaded message; a chat stays where it is.
        collection.scrollsToTop = false
        collection.keyboardDismissMode = .interactive
        collection.alwaysBounceVertical = true
        collection.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardSettled),
                                               name: UIResponder.keyboardDidHideNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardSettled),
                                               name: UIResponder.keyboardDidShowNotification, object: nil)
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyboardStarted), name: name, object: nil)
        }
        collection.topEdgeEffect.style = .soft
        collection.bottomEdgeEffect.style = .soft
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        collection.addGestureRecognizer(tap)
        view.addSubview(collection)
        // Messages wait while Hivee is half-visible or in the background; back in front, the ones in
        // view pop in and count as read.
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.revealSeen() }
        }
        // Past midnight "Today" becomes "Yesterday"; a new time zone can move messages to another day.
        for name in [Notification.Name.NSCalendarDayChanged, UIApplication.significantTimeChangeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.dayChanged() }
            }
        }

        let cell = UICollectionView.CellRegistration<MessageCell, String> { [unowned self] cell, indexPath, id in
            // The list's name for the row; its header, if it has one, is named after it.
            let name = id
            let id = rowID(named: name)
            if Self.isPill(id) {
                let fadesIn = !shownPills.contains(name) && (!Self.isDayPill(id) || freshDays.contains(name))
                cell.show(AnyView(pill(id, at: indexPath.item, fadesIn: fadesIn)), in: self)
                shownPills.insert(name)
            } else if let message = messages[id] {
                cell.show(AnyView(row(message, at: indexPath.item, isRevealed: revealed.contains(id))), in: self)
            }
            cell.clipsToBounds = false
            cell.contentView.transform = .identity
            cell.contentView.isHidden = false
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collection) { collection, indexPath, id in
            collection.dequeueConfiguredReusableCell(using: cell, for: indexPath, item: id)
        }

        barHost.view.backgroundColor = .clear
        barHost.sizingOptions = .intrinsicContentSize
        barHost.safeAreaRegions = []
        addChild(barHost)
        view.addSubview(barHost.view)
        barHost.didMove(toParent: self)
        barHost.view.translatesAutoresizingMaskIntoConstraints = false
        view.keyboardLayoutGuide.followsUndockedKeyboard = true
        NSLayoutConstraint.activate([
            barHost.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            barHost.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            barHost.view.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        let edge = UIScrollEdgeElementContainerInteraction()
        edge.scrollView = collection
        edge.edge = .bottom
        barHost.view.addInteraction(edge)

        // Only a real update: the view can load before SwiftUI hands over any messages, and an
        // empty stand-in applied here would count as what the room opened with, so messages
        // already there when it reopens popped in again as new.
        if let pending {
            self.pending = nil
            apply(pending.messages, newMessageCount: pending.newMessageCount)
            hideWhileWaiting()
        }
    }

    private func row(_ message: ChatMessage, at index: Int, isRevealed: Bool) -> some View {
        let launch = launchSource(for: message)
        let items = rows[message.id] ?? [message]
        let content = MessageRow(message: message, retry: { [weak self] in self?.beginRetry(message) },
                      delete: { [weak self] in self?.beginDelete(message) },
                      download: { [weak self] in self?.download(message) },
                      open: { [weak self] in self?.open(message) },
                      isRevealed: isRevealed,
                      status: MessageStatusBadge.status(for: message), launchFrom: launch?.source,
                      launchDelay: launch?.delay ?? 0)
            .group(items, isFannedOut: fannedOut.contains(message.id),
                   fan: { [weak self] isOut in self?.fan(message.id, out: isOut) },
                   actions: StackItemActions(retry: { [weak self] in self?.beginRetry($0) },
                                           delete: { [weak self] in self?.beginDelete($0) },
                                           download: { [weak self] in self?.download($0) },
                                           open: { [weak self] in self?.open($0) }))
            .padding(.top, spacing(before: index))
            .padding(.horizontal, Metrics.margin)
            // Cells don't inherit the room's environment, so the room's way of opening links is
            // handed to each row.
            .environment(\.openURL, OpenURLAction { [weak self] url in
                self?.openLink(url)
                return .handled
            })
        // A message written here gains its preview card: the bubble grows around it while the
        // list makes room on the same timing (`grow`). SwiftUI places a view by its middle, so a
        // row whose height animates would grow from its middle, dipping before it settles. Hung
        // from the top of a frame that never changes size, it is placed on the same animation
        // as its growth, and so grows downward from where it is. The clear color fills the cell.
        return Color.clear.overlay(alignment: .top) {
            content
                .frame(height: Metrics.growthFrame, alignment: .top)
                // With Reduce Motion the card is simply there: nothing grows.
                .animation(reduceMotion ? nil : Motion.gentle, value: MessageContent.previewTarget(of: message) != nil)
        }
        // A reused cell starts over as its new message, with nothing animating across.
        .id(name(message.id))
    }

    /// The name the list knows a row or its time header by: its id, unless it is a stack that
    /// lost its first item (`names`).
    private func name(_ id: String) -> String {
        if Self.isDayPill(id) {
            return MessageDay.pillPrefix + name(String(id.dropFirst(MessageDay.pillPrefix.count)))
        }
        return names[id] ?? id
    }

    /// The row or time header the list knows by this name.
    private func rowID(named name: String) -> String { Self.rowID(named: name, in: named) }

    private static func rowID(named name: String, in named: [String: String]) -> String {
        if isDayPill(name) {
            return MessageDay.pillPrefix + rowID(named: String(name.dropFirst(MessageDay.pillPrefix.count)), in: named)
        }
        return named[name] ?? name
    }

    private static func isPill(_ id: String) -> Bool { id == newPill || id == leftPill || isDayPill(id) }
    private static func isDayPill(_ id: String) -> Bool { id.hasPrefix(MessageDay.pillPrefix) }

    /// A pill's text, with the part drawn bold (a time header's day), and what VoiceOver says for it.
    private func pillText(_ id: String) -> (bold: String, text: String, spoken: String) {
        switch id {
        case Self.newPill: return ("", "New", "New messages")
        case Self.leftPill: return ("", "Left the room", "The other person left the room")
        default:
            guard let date = dayDates[id] else { return ("", "", "") }
            let label = MessageDay.label(for: date)
            return (label.day, label.time, "\(label.day), \(label.time)")
        }
    }

    /// The time header above a day's first message or one after a pause, "New" above the first
    /// message that was unread, or "Left the room" at the end.
    private func pill(_ id: String, at index: Int, fadesIn: Bool) -> some View {
        let text = pillText(id)
        let shown = text.bold.isEmpty ? Text(text.text) : Text("\(Text(text.bold).fontWeight(.semibold)) \(text.text)")
        return SystemPill(shown, fadesIn: fadesIn)
            .accessibilityLabel(text.spoken)
            .frame(maxWidth: .infinity)
            .padding(.top, spacing(before: index))
            .padding(.horizontal, Metrics.margin)
    }

    private func height(at index: Int, width: CGFloat) -> CGFloat {
        let category = textSize
        if width != heightsWidth || category != heightsTextSize {
            heights = [:]
            heightsWidth = width
            heightsTextSize = category
        }
        guard order.indices.contains(index) else { return 0 }
        if Self.isPill(order[index]) {
            let text = pillText(order[index])
            let key = "\(order[index])|\(text.bold)|\(text.text)|\(spacing(before: index))"
            if let cached = heights[key] { return cached }
            sizer.rootView = AnyView(pill(order[index], at: index, fadesIn: false).environment(\.dynamicTypeSize, textSize))
            let measured = ceil(sizer.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height)
            heights[key] = measured
            return measured
        }
        guard let message = messages[order[index]] else { return 0 }
        if let held = heldHeights[message.id] { return held }
        let items = rows[message.id] ?? [message]
        // A stack is as tall spread out as folded (`StackLayout`), so it is measured folded.
        let key = "\(message.id)|\(message.text.hashValue)|\(message.file?.name.hashValue ?? 0)|\(spacing(before: index))"
            + "|\(message.linkPreview.map { "\($0.title.hashValue)x\($0.aspectRatio)x\($0.image != nil)" } ?? "")"
            + "|\(items.map(\.id).joined(separator: ","))"
        if let cached = heights[key] { return cached }
        sizer.rootView = AnyView(MessageRow(message: message).group(items, isFannedOut: false)
            .padding(.top, spacing(before: index))
            .padding(.horizontal, Metrics.margin).environment(\.dynamicTypeSize, textSize)
            // Each row is measured as a new view: state kept from the row measured before (a
            // preview card's decoded picture, say) would give this one that row's height.
            .id(key))
        let measured = ceil(sizer.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        heights[key] = measured
        return measured
    }

    private func spacing(before index: Int) -> CGFloat {
        guard index > 0, index < order.count else { return 0 }
        // A pill keeps the space of a new sender on both sides.
        guard let previous = messages[order[index - 1]], let current = messages[order[index]] else {
            return Metrics.newSenderSpacing
        }
        guard previous.isOutgoing == current.isOutgoing else { return Metrics.newSenderSpacing }
        // Bubbles in a quick run sit almost touching; a message without a bubble (a photo, video,
        // file or big emoji) gets more room around it instead, whatever the time between.
        guard MessageLook.for(previous).isBubble, MessageLook.for(current).isBubble else { return Metrics.unboxedSpacing }
        // Measured from the message just before, so a long run of quick messages stays together.
        let isBurst = current.date.timeIntervalSince(previous.date) < Metrics.burst
        return isBurst ? Metrics.sameSenderSpacing : Metrics.pauseSpacing
    }

    /// Where a message just sent here starts, and how long it waits: messages sent together leave
    /// one after another, a pop-in's stagger apart.
    private func launchSource(for message: ChatMessage) -> (source: LaunchSource, delay: TimeInterval)? {
        guard let launch, let position = launch.messageIDs.firstIndex(of: message.id), message.itemID == nil else { return nil }
        return (launch.source, Double(position) * Metrics.revealStagger)
    }

    /// Once a keyboard dragged away has gone, a conversation that was at its end when the drag
    /// began settles back there, so the newest message sits just above the composer again rather
    /// than half behind it.
    @objc private func keyboardSettled(_ note: Notification) {
        keyboardMoves = false
        if note.name == UIResponder.keyboardDidShowNotification { keyboardMayReturn = false }
        let waiting = keyboardWaits
        keyboardWaits = []
        waiting.forEach { $0.action() }
        guard dragsKeyboard else { return }
        dragsKeyboard = false
        if dragStartedAtEnd && !collection.isTracking {
            followsEnd = true
            collection.setContentOffset(CGPoint(x: 0, y: maxOffset), animated: !reduceMotion)
        }
    }

    @objc private func keyboardStarted(_ note: Notification) {
        keyboardMoves = true
        if note.name == UIResponder.keyboardWillHideNotification { keyboardMayReturn = !dragsKeyboard }
    }

    /// Runs `action` once the keyboard is at rest: at once if it is, and otherwise when it gets
    /// there or after `Metrics.keyboardWait`, whichever is first. A long-press menu puts the
    /// keyboard away and brings it back as it closes, moving the list with it; a row that left
    /// meanwhile moved the list a second way at the same time, and the list jumped. A keyboard
    /// that may be on its way back but hasn't started gets `Metrics.keyboardGrace` to start.
    private func afterKeyboard(_ action: @escaping () -> Void) {
        if keyboardMoves {
            whenKeyboardSettles(action)
        } else if keyboardMayReturn {
            // Asked once: if it doesn't come, it was put away for good and nothing waits again.
            keyboardMayReturn = false
            DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.keyboardGrace) { [weak self] in
                guard let self else { return }
                if keyboardMoves { whenKeyboardSettles(action) } else { action() }
            }
        } else {
            action()
        }
    }

    private func whenKeyboardSettles(_ action: @escaping () -> Void) {
        let id = UUID()
        keyboardWaits.append((id, action))
        DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.keyboardWait) { [weak self] in
            // Still waiting: the keyboard never said it finished, so it isn't taken as moving.
            guard let self, let index = keyboardWaits.firstIndex(where: { $0.id == id }) else { return }
            keyboardWaits.remove(at: index)
            keyboardMoves = false
            action()
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        dragStartedAtEnd = isAtEnd
        // The finger takes over from a scroll to a just-sent message still waiting to start.
        waitsToScrollToEnd = false
        if view.keyboardLayoutGuide.layoutFrame.height > view.safeAreaInsets.bottom { dragsKeyboard = true }
    }

    // MARK: Updates

    func update(messages list: [ChatMessage], newMessageCount: Int, isOutdated: Bool, hasLeft: Bool, launch: SendLaunch?,
                retry: @escaping (ChatMessage) -> Void, delete: @escaping (ChatMessage) -> Void,
                download: @escaping (ChatMessage) -> Void, open: @escaping (ChatMessage) -> Void, openLink: @escaping (URL) -> Void, seen: @escaping ([ChatMessage]) -> Void, bar: AnyView, reduceMotion: Bool,
                textSize: DynamicTypeSize) {
        self.launch = launch
        self.retry = retry
        self.delete = delete
        self.download = download
        self.open = open
        self.openLink = openLink
        self.seen = seen
        self.reduceMotion = reduceMotion
        if self.textSize != textSize {
            self.textSize = textSize
            // Rows are measured again at the new size.
            if isViewLoaded { collection.collectionViewLayout.invalidateLayout() }
        }
        self.hasLeft = hasLeft
        self.bar = bar
        let wasOutdated = self.isOutdated
        self.isOutdated = isOutdated
        showBar()
        // The first update can come before the view has loaded; it is applied then.
        guard isViewLoaded else {
            pending = (list, newMessageCount)
            return
        }
        apply(list, newMessageCount: newMessageCount)
        // A reload that changed nothing still lets the list open.
        if wasOutdated, !isOutdated { land() }
        hideWhileWaiting()
    }

    /// A list that waits for a reload before it lands stays unseen until then: the messages it
    /// already has would otherwise show at the wrong place first, then move. `land` shows it.
    /// It waits no longer than `Metrics.longestWait` (the engine can take seconds to come back):
    /// after that it opens with the messages it has, and what the reload brings comes in as new
    /// messages do.
    private func hideWhileWaiting() {
        guard !hasLanded else { return }
        collection.alpha = waitsForReload ? 0 : 1
        guard waitsForReload, !isWaitTimed else { return }
        isWaitTimed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.longestWait) { [weak self] in
            guard let self, !hasLanded else { return }
            hasWaitedEnough = true
            land()
            hideWhileWaiting()
        }
    }

    private func apply(_ list: [ChatMessage], newMessageCount: Int) {
        let oldOrder = order
        let oldNames = oldOrder.map(name)
        let oldNamed = named
        let oldMessages = messages
        let oldRows = rows
        let oldDayDates = dayDates
        let wasNearEnd = isNearEnd
        let wasAtEnd = isAtEnd
        let unseenBefore = firstWaitingInReach
        let isNewMessage = newMessageCount != self.newMessageCount
        self.newMessageCount = newMessageCount
        messages = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        shown = list
        let groups = MessageGroups.group(list)
        rows = Dictionary(groups.map { ($0[0].id, $0) }, uniquingKeysWith: { _, last in last })
        // A stack whose first item was deleted is now named after its next one. It is the same row:
        // seen or still waiting as before (rather than popping in again as new), and still spread out.
        func renamed(_ id: String) -> String? {
            if rows[id] != nil { return id }
            let old = Set((oldRows[id] ?? []).map(\.id))
            return rows.first { $0.value.contains { old.contains($0.id) } }?.key
        }
        var kept = names.filter { rows[$0.key] != nil }
        for id in oldRows.keys where rows[id] == nil {
            guard let new = renamed(id), oldRows[new] == nil else { continue }
            if revealed.remove(id) != nil { revealed.insert(new) }
            if waiting.remove(id) != nil { waiting.insert(new) }
            if firstUnread == id { firstUnread = new }
            // The list goes on knowing the row by the name it had, unless a row has that id again.
            let known = names[id] ?? id
            if known != new, rows[known] == nil { kept[new] = known }
        }
        // No two rows share a name, and none has another row's id for its name: an item that came
        // back as a row of its own takes its id back, and the stack is then known by its own.
        var taken = Set(rows.keys)
        names = kept.filter { taken.insert($0.value).inserted }
        named = Dictionary(names.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
        fannedOut = Set(fannedOut.compactMap(renamed))
        fannedOut.formIntersection(rows.filter { $0.value.count > 1 }.keys)
        revealing.formIntersection(rows.keys)
        let rowIDs = groups.map { $0[0].id }
        order = withPills(rowIDs)
        // A header that starts during the visit (a message arriving or sent after midnight or a
        // pause) fades in; headers there when the room opened, or loaded before it landed, are
        // simply there.
        if hasLanded {
            freshDays.formUnion(order.filter(Self.isDayPill).map(name).filter { !oldNames.contains($0) })
        }
        hasOpened = true
        guard order != oldOrder || messages != oldMessages || rows != oldRows else { return }
        // What is at the top of the screen now stays there, whatever changes height above it.
        let anchor = hasLanded ? topRow(in: oldOrder) : nil
        // A row with something from the other person still unread waits to be seen, whether it was
        // there when the room opened, arrived while it was open or came with a reload: nothing
        // unread is ever simply there, so nothing shown stays unread. Anything else is drawn in place.
        for id in order where !revealed.contains(id) && !waiting.contains(id) && !revealing.contains(id) {
            if rows[id]?.contains(where: { !$0.isOutgoing && $0.isUnread }) == true {
                waiting.insert(id)
            } else if popsRetried, let message = messages[id], message.isOutgoing, message.itemID == nil,
                      launch?.messageIDs.contains(id) != true {
                popsRetried = false
                waiting.insert(id)
            } else {
                revealed.insert(id)
            }
        }
        if !hasLanded {
            // Until the list lands, the first row waiting is where it will open, with "New" above
            // it: by the engine's own status rather than by counting back from the newest, so an
            // older message left unread is seen too. Picked before the rows are drawn.
            let unread = order.filter { rows[$0]?.contains { !$0.isOutgoing && $0.isUnread } == true }
            waiting.formUnion(unread)
            revealed.subtract(unread)
            firstUnread = unread.first
            order = withPills(rowIDs)
        }

        // Rows are matched to what the list has by its names for them, so a stack that lost its
        // first item is the same row changed, not one row gone and another new.
        let ids = order.map(name)
        let oldIndex = Dictionary(oldNames.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        /// What each row was called before this update, if it was there.
        let before = Dictionary(order.compactMap { id in oldIndex[name(id)].map { (id, oldOrder[$0]) } },
                                uniquingKeysWith: { first, _ in first })
        let removed = !Set(oldNames).isSubset(of: ids)
        let added = ids.contains { oldIndex[$0] == nil }
        // Rows whose message changed, or whose neighbor above changed or got a new time once
        // stored: the spacing depends on the one above.
        let reconfigure = order.enumerated().compactMap { index, id -> String? in
            guard let old = oldIndex[name(id)] else { return nil }
            let was = oldOrder[old]
            let above = index > 0 ? order[index - 1] : nil
            let aboveBefore = old > 0 ? oldOrder[old - 1] : nil
            let retimed = above.map { self.messages[$0]?.date != aboveBefore.flatMap { oldMessages[$0] }?.date } == true
            let neighborChanged = above.map(name) != (old > 0 ? oldNames[old - 1] : nil) || retimed
            // A header whose message got its stored time shows the new time.
            let retimedHeader = dayDates[id] != oldDayDates[was]
            return messages[id] != oldMessages[was] || rows[id] != oldRows[was] || neighborChanged || retimedHeader ? id : nil
        }
        // Every message going at once, as when the room is cleared: the ones on screen sweep out.
        if hasLanded, !reduceMotion, !oldMessages.isEmpty, oldMessages.keys.allSatisfy({ messages[$0] == nil }) {
            sweepOut(oldMessages, named: oldNamed)
        }
        var snapshot = NSDiffableDataSourceSnapshot<Int, String>()
        snapshot.appendSections([0])
        snapshot.appendItems(ids)
        snapshot.reconfigureItems(reconfigure.map(name))

        // Removals animate: the collection view closes the gap and moves the offset together.
        // Everything else applies at once; new bubbles animate themselves.
        // So does a stack gaining or losing items, whose row changes height between one item and more.
        let regrouped = reconfigure.contains { oldRows[before[$0] ?? $0]?.count != rows[$0]?.count }
        let animates = hasLanded && (removed || regrouped) && !added && !reduceMotion
        // A message written here that just gained its link's preview card: its row grows, animated
        // unless rows leave or regroup with it (those animate their own way).
        let grown = reconfigure.filter { id in
            guard let message = messages[id], let old = oldMessages[id] else { return false }
            return MessageContent.previewTarget(of: message) != nil && MessageContent.previewTarget(of: old) == nil
        }
        let grows = hasLanded && !grown.isEmpty && !removed && !regrouped && !reduceMotion
        if grows {
            for id in grown {
                guard let index = oldOrder.firstIndex(of: id), let frame = stack.frame(at: index) else { continue }
                heldHeights[id] = frame.height
            }
        }
        dataSource.apply(snapshot, animatingDifferences: animates)
        // A row that grows at once (Reduce Motion, or along with another change) is measured again.
        if !grown.isEmpty, !grows { collection.collectionViewLayout.invalidateLayout() }
        collection.layoutIfNeeded()

        if !hasLanded {
            land()
        } else if isNewMessage, let last = list.last, last.isOutgoing && last.itemID == nil {
            if !reduceMotion, launchSource(for: last) != nil {
                // A message leaving the field: scroll as it starts to rise, not while it slides.
                waitsToScrollToEnd = true
                DispatchQueue.main.asyncAfter(deadline: .now() + SendMotion.scrollDelay) { [weak self] in
                    guard let self, waitsToScrollToEnd else { return }
                    scrollToEnd(animated: true)
                }
            } else {
                scrollToEnd(animated: true)
            }
        } else if isNewMessage, wasNearEnd {
            // Messages from the other person: to the end, but not past the first one still to be
            // seen, so none scrolls by unseen. That is the first of several arriving at once (after
            // the app was away), or one that arrived earlier and is still waiting on screen or below
            // because nobody could see the room (Hivee half-visible, or in the background).
            let unseen = unseenBefore.flatMap(renamed)
            scrollToEnd(animated: true, keeping: order.first { waiting.contains($0) && ($0 == unseen || oldIndex[name($0)] == nil) })
        } else if order.last == Self.leftPill, oldOrder.last != Self.leftPill, wasNearEnd {
            // The other person just left: bring the pill into view like a new message.
            scrollToEnd(animated: true)
        } else if animates, regrouped, wasAtEnd, !collection.isTracking, !collection.isDecelerating {
            // A stack left with one item is a taller row: the end stays in view as it grows,
            // unless a finger has the list.
            scrollToEnd(animated: true)
        } else if grows {
            grow(keepingEnd: wasAtEnd, anchor: anchor)
        } else if !animates, wasAtEnd {
            scrollToEnd(animated: false)
        } else if !animates, let anchor {
            keep(anchor)
        }
        if !heldHeights.isEmpty {
            // A new message came with the growth: the row still grows, while the list goes where
            // the new message sent it, which may be short of the end.
            grow(keepingEnd: false, anchor: nil)
        }
        // Anything still unread in a row already drawn in place or about to pop in, such as an item
        // that joined a stack on screen, is seen once the row is on screen.
        joinedUnseen = Set(rows.filter { revealed.contains($0.key) || revealing.contains($0.key) }.values.joined()
            .filter { !$0.isOutgoing && $0.isUnread }.map(\.id))
        revealSeen()
    }

    // MARK: Stacks

    /// Spreads a stack out into a strip of its items, or folds it back; only one is spread out at a
    /// time. The rows around it move to make room on the shared spring.
    private func fan(_ id: String, out: Bool) {
        let ids = out ? fannedOut.union([id]) : fannedOut.subtracting([id])
        setFannedOut(out ? [id] : ids, changed: fannedOut.union(ids))
    }

    private func setFannedOut(_ ids: Set<String>, changed: Set<String>) {
        guard ids != fannedOut else { return }
        fannedOut = ids
        reconfigure(Array(changed))
        if reduceMotion {
            collection.collectionViewLayout.invalidateLayout()
            collection.layoutIfNeeded()
        } else {
            UIView.animate(springDuration: 0.45, bounce: 0) {
                self.collection.collectionViewLayout.invalidateLayout()
                self.collection.layoutIfNeeded()
            }
        }
    }

    /// Folds a spread-out stack once it has scrolled out of view.
    private func foldOffscreen() {
        guard let id = fannedOut.first, let index = order.firstIndex(of: id),
              let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame else { return }
        if !frame.intersects(collection.bounds) { setFannedOut([], changed: fannedOut) }
    }

    @objc private func tapped(_ tap: UITapGestureRecognizer) {
        view.endEditing(true)
    }

    /// A finger going down anywhere on the room's screen but on the spread-out stack folds it back:
    /// on another message, the composer or the top bar, or to start scrolling. Touches on what is
    /// shown over the screen, such as a stack item's long-press menu, don't count.
    private func touchedDown(_ touch: UITouch) {
        guard let id = fannedOut.first, let index = order.firstIndex(of: id),
              let root = view.window?.rootViewController?.view, touch.view?.isDescendant(of: root) == true,
              let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame else { return }
        if !frame.contains(touch.location(in: collection)) { setFannedOut([], changed: fannedOut) }
    }

    // MARK: Unread and new messages

    /// The messages with the room's notes: a time header above the first message of each day and
    /// above one that comes after a pause (`MessageDay.startsHeader`), "New" right above the first
    /// message that was unread while it is there (unless a header already sits there), and "Left
    /// the room" after the last one once the other person has left.
    private func withPills(_ ids: [String]) -> [String] {
        var result: [String] = []
        var lastDate: Date?
        dayDates = [:]
        for id in ids {
            if let message = messages[id] {
                if MessageDay.startsHeader(at: message.date, after: lastDate) {
                    let header = MessageDay.pillPrefix + id
                    result.append(header)
                    dayDates[header] = message.date
                }
                // A stack's row id is its first item; the pause is measured from its last.
                lastDate = rows[id]?.last?.date ?? message.date
            }
            if id == firstUnread, !Self.isDayPill(result.last ?? "") { result.append(Self.newPill) }
            result.append(id)
        }
        if hasLeft { result.append(Self.leftPill) }
        return result
    }

    /// The day changed, or the time zone: messages are grouped by day again and the time headers
    /// renamed, so a room left open overnight no longer says "Today" for yesterday.
    private func dayChanged() {
        guard isViewLoaded, hasOpened else { return }
        apply(shown, newMessageCount: newMessageCount)
        reconfigure(order.filter { Self.isDayPill($0) })
        collection.collectionViewLayout.invalidateLayout()
    }

    /// Opens the list once it has messages and its size: with the first message that was unread
    /// a little above the bar and the ones after it waiting, or at the end when nothing was unread.
    /// Near the top it stops at the top, and everything unread that fits pops in at once.
    private func land() {
        guard !hasLanded, !waitsForReload, !order.isEmpty, hasInsets, collection.bounds.height > 0 else { return }
        hasLanded = true
        collection.layoutIfNeeded()
        // Hidden while it waited for a reload: it fades in where it lands, or is simply there if
        // the room is not on screen yet.
        if collection.alpha < 1 {
            if view.window == nil {
                collection.alpha = 1
            } else {
                UIView.animate(withDuration: Metrics.landFade) { self.collection.alpha = 1 }
            }
        }
        guard let index = order.firstIndex(where: waiting.contains),
              let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame else {
            scrollToEnd(animated: false)
            return
        }
        let y = frame.maxY + collection.contentInset.bottom - collection.bounds.height + Metrics.unreadLead
        collection.contentOffset.y = min(max(y, -collection.contentInset.top), maxOffset)
        followsEnd = isAtEnd
        revealSeen()
    }

    /// The first row still waiting to be seen that is on screen or below it. One above the screen
    /// was passed by and no longer holds the list back.
    private var firstWaitingInReach: String? {
        guard hasLanded, !waiting.isEmpty else { return nil }
        let top = collection.contentOffset.y + collection.contentInset.top
        return order.enumerated().first { index, id in
            waiting.contains(id)
                && (stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame.maxY ?? 0) > top
        }?.element
    }

    /// Pops in each waiting message as soon as its row starts coming onto the screen: its top above
    /// the bottom edge, or above the keyboard while it is open (where the bar sits). That is usually
    /// behind the bar, so the pop-in shows through it as a hint that there is more below. Rows seen
    /// together pop in one after another, top to bottom. A row above the screen waits like one
    /// below it, until it is scrolled to.
    private func revealSeen() {
        // Nobody can see the room while Hivee is half-visible (app switcher, Control Center) or in
        // the background finishing a transfer, so nothing pops in or counts as read until it is back.
        guard hasLanded, !waiting.isEmpty || !joinedUnseen.isEmpty,
              UIApplication.shared.applicationState == .active else { return }
        let line = collection.contentOffset.y + barHost.view.frame.maxY
        let now = CACurrentMediaTime()
        var seenNow: [ChatMessage] = []
        defer {
            // Outside the view update this may run in, since it changes the room's unread count.
            if !seenNow.isEmpty { DispatchQueue.main.async { [seen] in seen(seenNow) } }
        }
        let top = collection.contentOffset.y + collection.adjustedContentInset.top
        // Unread items in a row already shown: seen once any of the row is on screen.
        if !joinedUnseen.isEmpty {
            for (index, id) in order.enumerated() {
                guard let items = rows[id], items.contains(where: { joinedUnseen.contains($0.id) }),
                      let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame,
                      frame.minY < line, frame.maxY > top else { continue }
                let joined = items.filter { joinedUnseen.contains($0.id) }
                joinedUnseen.subtract(joined.map(\.id))
                seenNow += joined
            }
        }
        for (index, id) in order.enumerated() where waiting.contains(id) {
            guard let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame,
                  frame.minY < line, frame.maxY > top else { continue }
            waiting.remove(id)
            revealing.insert(id)
            seenNow += (rows[id] ?? []).filter { !$0.isOutgoing }
            let start = max(now, nextReveal)
            nextReveal = start + Metrics.revealStagger
            DispatchQueue.main.asyncAfter(deadline: .now() + (start - now)) { [weak self] in
                // Gone meanwhile (deleted, or its stack renamed): nothing to pop in.
                guard let self, revealing.remove(id) != nil, messages[id] != nil else { return }
                revealed.insert(id)
                reconfigure([id])
            }
        }
    }

    private func reconfigure(_ ids: [String]) {
        var snapshot = dataSource.snapshot()
        let ids = ids.map(name).filter { snapshot.indexOfItem($0) != nil }
        guard !ids.isEmpty else { return }
        snapshot.reconfigureItems(ids)
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    // MARK: Deleting

    /// The pop-in in reverse: a picture of the row slides to its own side's edge while shrinking
    /// into its bottom corner, and at the same time the row is deleted, so the rows around it
    /// close the gap. The row itself is gone at once; only the picture moves.
    private func beginDelete(_ message: ChatMessage) {
        // The menu runs this while its preview of the row is still on screen; a slide started now
        // plays hidden under that preview, which then just fades. Starting once the menu has
        // closed (about the length of its own closing animation) keeps the slide visible.
        DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.menuClose) { [weak self] in
            self?.afterKeyboard { [weak self] in
                guard let self else { return }
                slideOut(message, then: delete)
            }
        }
    }

    /// A retried message leaves the way a deleted one does, and the copy sent in its place pops in.
    private func beginRetry(_ message: ChatMessage) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Metrics.menuClose) { [weak self] in
            self?.afterKeyboard { [weak self] in
                guard let self else { return }
                popsRetried = true
                slideOut(message, then: retry)
            }
        }
    }

    private func slideOut(_ message: ChatMessage, then remove: (ChatMessage) -> Void) {
        // An item of a stack leaves with the strip's own animation; only a row of its own slides.
        guard !reduceMotion, rows[message.id]?.count == 1, let index = order.firstIndex(of: message.id),
              let cell = collection.cellForItem(at: IndexPath(item: index, section: 0)),
              let picture = cell.contentView.snapshotView(afterScreenUpdates: true) else {
            remove(message)
            return
        }
        picture.frame = collection.convert(cell.contentView.frame, from: cell)
        collection.addSubview(picture)
        // The row itself leaves unseen: otherwise the collection view's own removal fades it in
        // place under the picture.
        cell.contentView.isHidden = true
        remove(message)
        slide(picture, outgoing: message.isOutgoing)
    }

    /// The rows on screen when every message goes at once: each bubble's picture slides out as a
    /// deleted one does, the bottom one first and each one above a moment later, and the day and
    /// "New" pills fade. The pictures sit over the list but under the bar, outside the scrolling
    /// content, so the list emptying and its offset jumping back don't move them. "Left the room"
    /// stays and simply moves up with the list.
    private func sweepOut(_ oldMessages: [String: ChatMessage], named: [String: String]) {
        let shown = collection.bounds.inset(by: collection.contentInset)
        let cells = collection.indexPathsForVisibleItems.sorted { $0.item > $1.item }.compactMap { indexPath in
            collection.cellForItem(at: indexPath).flatMap { cell in
                dataSource.itemIdentifier(for: indexPath).map { (cell: cell, id: Self.rowID(named: $0, in: named)) }
            }
        }
        var delay: TimeInterval = 0
        for (cell, id) in cells where id != Self.leftPill && !cell.contentView.isHidden && cell.frame.intersects(shown) {
            guard let picture = cell.contentView.snapshotView(afterScreenUpdates: false) else { continue }
            picture.frame = view.convert(cell.contentView.frame, from: cell)
            view.insertSubview(picture, belowSubview: barHost.view)
            cell.contentView.isHidden = true
            if let message = oldMessages[id] {
                slide(picture, outgoing: message.isOutgoing, delay: delay)
                delay += Metrics.clearStagger
            } else {
                UIView.animate(withDuration: Metrics.clearFade) {
                    picture.alpha = 0
                } completion: { _ in
                    picture.removeFromSuperview()
                }
            }
        }
    }

    /// The pop-in in reverse for a row's picture: it slides to its bubble's side while shrinking
    /// into the bottom corner on that side, then goes.
    private func slide(_ picture: UIView, outgoing: Bool, delay: TimeInterval = 0) {
        // Scale about the row's bottom corner on the bubble's side: the bubble sits against that
        // side, so it shrinks into its own corner.
        let size = picture.bounds.size
        let frame = picture.frame
        picture.layer.anchorPoint = CGPoint(x: outgoing ? 1 : 0, y: 1)
        picture.frame = frame
        let slide = outgoing ? size.width : -size.width
        UIView.animate(springDuration: 0.4, bounce: 0, delay: delay) {
            picture.transform = CGAffineTransform(translationX: slide, y: 0)
                .scaledBy(x: Metrics.removalScale, y: Metrics.removalScale)
        } completion: { _ in
            picture.removeFromSuperview()
        }
    }

    // MARK: Scrolling

    private var maxOffset: CGFloat {
        max(-collection.contentInset.top,
            collection.contentSize.height + collection.contentInset.bottom - collection.bounds.height)
    }

    private var isAtEnd: Bool { collection != nil && collection.contentOffset.y >= maxOffset - 1 }
    private var isNearEnd: Bool { collection != nil && collection.contentOffset.y >= maxOffset - Metrics.nearEnd }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        scrollsToEnd = false
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.isTracking || scrollView.isDecelerating { followsEnd = isAtEnd }
        revealSeen()
        foldOffscreen()
    }

    /// The first row showing under the header, and where its top is on screen.
    private func topRow(in order: [String]) -> (id: String, y: CGFloat)? {
        let top = collection.contentOffset.y + collection.contentInset.top
        for (index, id) in order.enumerated() {
            guard let frame = stack.frame(at: index), frame.maxY > top else { continue }
            return (id, frame.minY - collection.contentOffset.y)
        }
        return nil
    }

    /// Puts the row back where it was on screen after rows above it changed height, unless a
    /// finger, a coasting list or a scroll to the end has the list.
    private func keep(_ anchor: (id: String, y: CGFloat)) {
        guard !collection.isTracking, !collection.isDecelerating, !scrollsToEnd, !waitsToScrollToEnd,
              let index = order.firstIndex(of: anchor.id), let frame = stack.frame(at: index) else { return }
        let y = min(max(frame.minY - anchor.y, -collection.contentInset.top), maxOffset)
        if abs(y - collection.contentOffset.y) > 0.5 { collection.contentOffset.y = y }
    }

    /// Lets the rows held at their old heights take their new ones, in one animation on the
    /// timing the bubble grows with: a list at its end stays there, so the bubble's top and the
    /// messages above it rise; anywhere else what is at the top of the screen stays put. A finger
    /// on the list keeps the scroll position, and a scroll already running to the end is aimed at
    /// the new end.
    private func grow(keepingEnd: Bool, anchor: (id: String, y: CGFloat)?) {
        heldHeights = [:]
        let atEnd = keepingEnd || followsEnd
        UIView.animate(springDuration: Motion.gentleDuration, bounce: 0, options: [.allowUserInteraction]) {
            self.collection.collectionViewLayout.invalidateLayout()
            // The bubbles grow on SwiftUI's timing: their hosts take the new size at once.
            MessageCell.snapsHosts = true
            self.collection.layoutIfNeeded()
            MessageCell.snapsHosts = false
            guard !self.collection.isTracking, !self.collection.isDecelerating, !self.scrollsToEnd,
                  !self.waitsToScrollToEnd else { return }
            if atEnd {
                self.collection.contentOffset.y = self.maxOffset
            } else if let anchor {
                self.keep(anchor)
            }
        }
        if scrollsToEnd { collection.setContentOffset(CGPoint(x: 0, y: maxOffset), animated: true) }
    }

    /// Scrolls to the end, or only as far as keeps the row `first` in view: when the end is more
    /// than a screen below it, that row stops at the top and the rest stays below to scroll to.
    private func scrollToEnd(animated: Bool, keeping first: String? = nil) {
        waitsToScrollToEnd = false
        collection.layoutIfNeeded()
        var y = maxOffset
        if let first, var index = order.firstIndex(of: first) {
            // A day's pill right above it stays in view with it.
            if index > 0, Self.isPill(order[index - 1]) { index -= 1 }
            if let frame = stack.layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame {
                y = min(y, frame.minY - collection.contentInset.top)
            }
        }
        followsEnd = y >= maxOffset - 1
        let target = CGPoint(x: 0, y: y)
        if animated && !reduceMotion {
            scrollsToEnd = followsEnd
            collection.setContentOffset(target, animated: true)
        } else {
            collection.contentOffset = target
        }
    }

    /// Watches every touch on the window while the room is on screen, for `touchedDown`.
    private lazy var touchObserver = TouchDownObserver { [weak self] in self?.touchedDown($0) }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.window?.addGestureRecognizer(touchObserver)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        touchObserver.view?.removeGestureRecognizer(touchObserver)
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        guard let collection else { return showBar() }
        // New side safe areas (rotating, or the iPhone Duo's status bar column moving from the side
        // to the top) give the rows a new width and the conversation a new height, after the size
        // change has already been handled; a list at its end stays there.
        let wasAtEnd = !waitsToScrollToEnd && (followsEnd || isAtEnd)
        collection.collectionViewLayout.invalidateLayout()
        if wasAtEnd && hasLanded { scrollToEnd(animated: false) }
        showBar()
    }

    /// The bar spans the screen, edge to edge, without safe areas of its own (they moved it while
    /// the keyboard came and went). The side ones, such as the iPhone Duo's status bar column or the
    /// Dynamic Island in landscape, are handed to it so its controls stay clear of them.
    private func showBar() {
        let safe = isViewLoaded ? view.safeAreaInsets : .zero
        let isRightToLeft = isViewLoaded && view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let sides = EdgeInsets(top: 0, leading: isRightToLeft ? safe.right : safe.left,
                               bottom: 0, trailing: isRightToLeft ? safe.left : safe.right)
        barHost.rootView = AnyView(bar.environment(\.barSideInsets, sides))
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let wasAtEnd = !waitsToScrollToEnd && (followsEnd || isAtEnd)
        if collection.frame != view.bounds { collection.frame = view.bounds }
        let bottom = view.bounds.maxY - barHost.view.frame.minY + Metrics.margin
        let top = view.safeAreaInsets.top + Metrics.margin
        let old = collection.contentInset
        hasInsets = true
        if old.top != top || old.bottom != bottom {
            collection.contentInset = UIEdgeInsets(top: top, left: 0, bottom: bottom, right: 0)
            collection.verticalScrollIndicatorInsets = collection.contentInset
            // The bar (composer, footer, keyboard) moved: the conversation moves with it, so what
            // sat just above it stays there; at the end, the end stays in view. While the finger
            // drags the keyboard down, the finger owns the scroll position.
            if dragsKeyboard || collection.isTracking {
                collection.contentOffset.y = min(collection.contentOffset.y, maxOffset)
            } else if scrollsToEnd {
                // A send that shrinks the composer back to one line changes the bar while the
                // list is scrolling to the new message; setting the offset here stopped that
                // scroll and the list jumped. Aim the running scroll at the new end instead.
                collection.setContentOffset(CGPoint(x: 0, y: maxOffset), animated: true)
            } else {
                let y = wasAtEnd ? maxOffset : collection.contentOffset.y + (bottom - old.bottom) + (old.top - top)
                collection.contentOffset.y = min(max(y, -top), maxOffset)
            }
        }
        if view.bounds.width != lastWidth {
            lastWidth = view.bounds.width
            if wasAtEnd && hasLanded { scrollToEnd(animated: false) }
        }
        land()
    }
}
#endif

#if os(iOS)
/// The conversation's rows stacked top to bottom at heights the controller measured, so the
/// content size is always exact. Rows that leave do so in place (their picture animates
/// separately); rows that arrive appear in place (their bubbles animate themselves).
final class MessageStackLayout: UICollectionViewLayout {
    var height: (Int, CGFloat) -> CGFloat = { _, _ in 0 }
    /// The side safe areas the rows stay inside. The screen's, from the controller: the collection
    /// view's own catch up a pass later while rotating, so rows measured with them came out at the
    /// old width and the conversation's height changed after it had been kept at its end.
    var sideInsets: () -> UIEdgeInsets = { .zero }
    /// The row drawn above the others: a spread-out stack, whose longer file names may reach past
    /// its bottom over the rows below.
    var raisedIndex: () -> Int? = { nil }
    private var frames: [CGRect] = []
    private var contentHeight: CGFloat = 0

    override func prepare() {
        super.prepare()
        guard let collectionView else { return }
        // Rows stay inside the side safe areas (the Dynamic Island and rounded corners in
        // landscape); the list itself still scrolls edge to edge.
        let safe = sideInsets()
        let width = collectionView.bounds.width - safe.left - safe.right
        let count = collectionView.numberOfSections > 0 ? collectionView.numberOfItems(inSection: 0) : 0
        var y: CGFloat = 0
        frames = (0..<count).map { index in
            let h = height(index, width)
            defer { y += h }
            return CGRect(x: safe.left, y: y, width: width, height: h)
        }
        contentHeight = y
    }

    override var collectionViewContentSize: CGSize {
        CGSize(width: collectionView?.bounds.width ?? 0, height: contentHeight)
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        frames.indices.filter { frames[$0].intersects(rect) }.map { attributes(at: $0) }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        frames.indices.contains(indexPath.item) ? attributes(at: indexPath.item) : nil
    }

    /// Where the row at the index is, as last laid out.
    func frame(at index: Int) -> CGRect? {
        frames.indices.contains(index) ? frames[index] : nil
    }

    private func attributes(at index: Int) -> UICollectionViewLayoutAttributes {
        let attributes = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: index, section: 0))
        attributes.frame = frames[index]
        attributes.zIndex = index == raisedIndex() ? 1 : 0
        return attributes
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        newBounds.width != collectionView?.bounds.width
    }

    override func initialLayoutAttributesForAppearingItem(at itemIndexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        layoutAttributesForItem(at: itemIndexPath)
    }

    override func finalLayoutAttributesForDisappearingItem(at itemIndexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        let attributes = super.finalLayoutAttributesForDisappearingItem(at: itemIndexPath)?.copy() as? UICollectionViewLayoutAttributes
        attributes?.alpha = 0
        return attributes
    }
}
#endif

#if os(iOS)
/// A row that hosts its SwiftUI bubble in a view that always fills the row exactly. The system's
/// hosting configuration sized the bubble on its own and could keep a reused row's previous height,
/// so a two-line message came into view cut to one line.
final class MessageCell: UICollectionViewCell {
    /// Set while the list lays out rows for a growing bubble (`grow`).
    static var snapsHosts = false
    private var host: UIHostingController<AnyView>?

    func show(_ row: AnyView, in parent: UIViewController) {
        if let host {
            host.rootView = row
        } else {
            let host = UIHostingController(rootView: row)
            host.view.backgroundColor = .clear
            host.sizingOptions = []
            host.safeAreaRegions = []
            parent.addChild(host)
            contentView.addSubview(host.view)
            host.didMove(toParent: parent)
            self.host = host
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if Self.snapsHosts {
            // The list is animating a row to the height of a bubble that grows on its own SwiftUI
            // timing: a second animation, of its host, would pull the bubble out of step.
            UIView.performWithoutAnimation { host?.view.frame = contentView.bounds }
        } else {
            host?.view.frame = contentView.bounds
        }
    }
}
#endif

#if os(iOS)
/// Tells `began` about each finger that goes down in its view, without ever recognizing anything,
/// so every other gesture and control there works as before.
final class TouchDownObserver: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let began: (UITouch) -> Void

    init(began: @escaping (UITouch) -> Void) {
        self.began = began
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        touches.forEach(began)
        state = .failed
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
#endif

#if DEBUG
/// A conversation over several days, made up once, that opens at the first of `unread` unread
/// messages from the other person; scrolling down pops in the rest. With `endsLate` it ends with a
/// message that arrived late, written yesterday, under today's: "Yesterday" shows a second time.
struct MessageCollectionGallery: View {
    private let messages: [ChatMessage]

    init(unread: Int, endsLate: Bool = false) {
        var messages = DemoMessages.conversation(count: 40, unread: unread)
        if endsLate {
            let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
            messages.append(.stored(itemID: 1000, isOutgoing: false, text: "Wrote this last night, no signal 🙈", date: yesterday))
        }
        self.messages = messages
    }

    var body: some View {
        MessageCollection(messages: messages, newMessageCount: 0, bar: EmptyView())
            .ignoresSafeArea()
            .background(PreviewRoomColor(index: 2))
    }
}

/// A short conversation from yesterday that keeps receiving: five messages from the other person
/// arrive one by one, each popping in, the way live messages do; "Today" fades in above the first.
struct ReceivingMessagesGallery: View {
    @State private var conversation = Conversation(messages: Array(DemoMessages.conversation(count: 4, endingDaysAgo: 1).dropLast()))
    private static let incoming = ["Are you there?", "Just landed 🛬", "The queue at passport control is endless",
                                   "Grabbing a coffee first", "See you in 20!"]

    var body: some View {
        MessageCollection(messages: conversation.messages, newMessageCount: conversation.newMessageCount,
                          bar: EmptyView())
            .ignoresSafeArea()
            .background(PreviewRoomColor(index: 2))
            .task {
                for (index, text) in Self.incoming.enumerated() {
                    try? await Task.sleep(for: .seconds(1.2))
                    conversation.apply([.stored(itemID: Int64(100 + index), isOutgoing: false, text: text, date: .now,
                                                isUnread: true)])
                }
            }
    }
}

/// A room opened as Hivee comes back from the background: the list stays hidden while it waits for
/// its reload, then fades in at the first of two new messages, under "New". A few seconds later
/// thirty more arrive at once, more than fit, and the list scrolls only until the first of them is
/// at the top; scrolling down pops in the rest. With a reload slower than the longest wait, the
/// list fades in at its end with the messages it has, and the two new ones pop in when they come.
struct CatchingUpMessagesGallery: View {
    /// How long the reload takes.
    var reload: Duration = .seconds(0.7)
    @State private var conversation: Conversation = {
        var conversation = Conversation()
        conversation.load(DemoMessages.conversation(count: 30))
        return conversation
    }()
    @State private var isOutdated = true

    private static func incoming(_ range: Range<Int>) -> [ChatMessage] {
        range.map { .stored(itemID: Int64(100 + $0), isOutgoing: false, text: "New message \($0 + 1)", date: .now, isUnread: true) }
    }

    var body: some View {
        MessageCollection(messages: conversation.messages, newMessageCount: conversation.newMessageCount,
                          isOutdated: isOutdated,
                          seen: { seen in conversation.markRead(Set(seen.compactMap(\.itemID))) },
                          bar: EmptyView())
            .ignoresSafeArea()
            .background(PreviewRoomColor(index: 2))
            .task {
                try? await Task.sleep(for: reload)
                conversation.load(conversation.messages + Self.incoming(0..<2))
                isOutdated = false
                try? await Task.sleep(for: .seconds(4))
                conversation.apply(Self.incoming(2..<32))
            }
    }
}

/// A message written here gains its link's preview card a moment after it is sent, as when its
/// page has been read: at the end of the list the bubble grows downward and the messages above
/// rise. Three are sent in turn; the second has no picture, and the last comes with a reply.
struct LinkPreviewArrivingGallery: View {
    @State private var conversation = Conversation(messages: DemoMessages.conversation(count: 8, endingDaysAgo: 0))
    private static let sent = ["Have a look: example.com/menu", "And this one https://example.org", "Booked! example.net/table"]

    var body: some View {
        MessageCollection(messages: conversation.messages, newMessageCount: conversation.newMessageCount,
                          bar: EmptyView())
            .ignoresSafeArea()
            .background(PreviewRoomColor(index: 2))
            .task {
                for (index, text) in Self.sent.enumerated() {
                    try? await Task.sleep(for: .seconds(1.5))
                    let message = ChatMessage.local(text: text)
                    conversation.append(message)
                    try? await Task.sleep(for: .seconds(1.2))
                    guard let page = MessageLinks.pageToPreview(in: text) else { continue }
                    let preview = LinkPreview(address: page.absoluteString, title: "A made-up page about \(MessageLinks.siteName(of: page))",
                                              image: index == 1 ? nil : DemoMessages.photoPreview(width: 240, height: 126),
                                              aspectRatio: 240.0 / 126)
                    conversation.setLinkPreview(preview, of: message.id)
                    if index == 2 {
                        conversation.apply([.stored(itemID: 500, isOutgoing: false, text: "See you there!", date: .now)])
                    }
                }
            }
    }
}

#Preview("Unread") { MessageCollectionGallery(unread: 6) }
/// The first unread message is also the first of its day: its time header stands alone, without "New".
#Preview("Unread from a new day") { MessageCollectionGallery(unread: 3) }
#Preview("Late message from an earlier day") { MessageCollectionGallery(unread: 0, endsLate: true) }
#Preview("Receiving") { ReceivingMessagesGallery() }
#Preview("Catching up") { CatchingUpMessagesGallery() }
#Preview("Catching up, slow reload") { CatchingUpMessagesGallery(reload: .seconds(3)) }
#Preview("Link preview arriving") { LinkPreviewArrivingGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { MessageCollectionGallery(unread: 6) }
#endif
