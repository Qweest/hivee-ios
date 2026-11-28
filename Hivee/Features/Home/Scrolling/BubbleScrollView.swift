#if os(iOS)
import SwiftUI
import Combine
import UIKit

/// One viewport publisher for the whole field, never one geometry observer per bubble.
final class BubbleViewport: ObservableObject {
    @Published fileprivate(set) var rect: CGRect = .zero
    @Published fileprivate(set) var stickyRect: CGRect = .zero
}

private final class BubbleUIScrollView: UIScrollView {
    // SwiftUI buttons must relinquish a touch when the native pan recognizer begins.
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

struct BubbleScrollView: UIViewControllerRepresentable {
    let layout: HoneycombLayout
    let transitionNamespace: Namespace.ID
    let transitionRoomID: UUID?
    /// A room Home glides to by itself, such as one about to open from its invite link.
    var focusRoomID: UUID? = nil
    /// Moves to `focusRoomID` in one step instead of gliding, as for a tapped notification.
    var focusJumps = false
    let vanishingRoomIDs: Set<UUID>
    let unreadCounts: [UUID: Int]
    let intro: HomeIntro
    let reduceMotion: Bool
    /// Editing rooms: every room bubble wobbles.
    var isEditing = false
    var beginEditing: () -> Void = {}
    var endEditing: () -> Void = {}
    /// A room's delete button was tapped while editing.
    var deleteRoom: (Room) -> Void = { _ in }
    let addRoom: () -> Void
    let openRoom: (Room) -> Void

    /// Everything the field draws apart from the visible area: when it changes, the field's content
    /// is rebuilt; scrolling and resizing only publish the viewport.
    fileprivate struct ContentKey: Equatable {
        let revision: Int
        let detailsVersion: Int
        let transitionRoomID: UUID?
        let vanishingRoomIDs: Set<UUID>
        let unreadCounts: [UUID: Int]
        let intro: HomeIntro
        let reduceMotion: Bool
        let isEditing: Bool
    }

    fileprivate var contentKey: ContentKey {
        ContentKey(revision: layout.revision, detailsVersion: layout.detailsVersion, transitionRoomID: transitionRoomID,
                   vanishingRoomIDs: vanishingRoomIDs, unreadCounts: unreadCounts, intro: intro, reduceMotion: reduceMotion,
                   isEditing: isEditing)
    }

    func makeUIViewController(context: Context) -> BubbleScrollController {
        BubbleScrollController(configuration: self)
    }

    func updateUIViewController(_ controller: BubbleScrollController, context: Context) {
        controller.update(configuration: self)
    }
}

final class BubbleScrollController: UIViewController, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    private var configuration: BubbleScrollView
    private let scroll = BubbleUIScrollView()
    private let viewport = BubbleViewport()
    private lazy var host = UIHostingController(rootView: content)
    /// What the host is drawing now; the content is rebuilt only when this changes.
    private var shownContent: BubbleScrollView.ContentKey?
    // Keep SwiftUI's local coordinate system fixed while native scroll bounds grow.
    // The host covers a generous world region; only viewport-culled bubbles render.
    private let hostingSize = CGSize(width: 65536, height: 65536)
    private var origin = CGPoint.zero
    private var lastSize = CGSize.zero
    private var lastUsableRect = CGRect.zero
    private var appliedRevision = -1
    private var adjusting = false
    private var notificationScheduled = false
    /// SwiftUI is updating the representable; publishing now would change state mid-update.
    private var isUpdating = false
    private var focusedRoomID: UUID?
    /// The last `focusRoomID` glided to, so each request moves the camera once.
    private var requestedFocusID: UUID?
    /// The room VoiceOver's Rooms rotor last moved to.
    private var rotorRoomID: UUID?
    /// A light tick each time another bubble comes to the middle of the screen while the user
    /// scrolls, like the Digital Crown's detents on Apple Watch or a picker wheel on iPhone.
    private lazy var detent = UISelectionFeedbackGenerator(view: view)
    private var centeredCell: HoneycombCell?
    private var lastDetent: TimeInterval = 0
    /// Ticks closer together than this are skipped, so a hard fling taps rather than buzzes.
    private static let detentInterval: TimeInterval = 0.04
    /// The firm tap when holding starts editing, like the Home Screen's.
    private lazy var editingFeedback = UIImpactFeedbackGenerator(style: .medium, view: view)

    init(configuration: BubbleScrollView) {
        self.configuration = configuration
        focusedRoomID = configuration.layout.insertedRoomID
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        scroll.delegate = self
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.alwaysBounceHorizontal = true
        scroll.alwaysBounceVertical = true
        // Tapping the status bar would fling the field to its top edge; Home stays where it is.
        scroll.scrollsToTop = false
        // Left at their defaults on purpose: touches start on a bubble after a short delay
        // (`delaysContentTouches`) and are cancelled once a pan begins (`canCancelContentTouches`,
        // with `touchesShouldCancel` always agreeing), and the field pans in any direction.
        scroll.backgroundColor = .clear
        // Holding a bubble or the empty field starts editing. The press cancels the touch it holds,
        // so the bubble under the finger does not open when it lifts; moving the finger first scrolls.
        let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        press.minimumPressDuration = BubbleAppearance.Wobble.pressDuration
        press.delegate = self
        scroll.addGestureRecognizer(press)
        view.addSubview(scroll)
        // Rooms near the edges are drawn small and hidden from VoiceOver; the rotor reaches every
        // room in ring order, bringing each to the middle of the screen.
        view.accessibilityCustomRotors = [UIAccessibilityCustomRotor(name: "Rooms") { [weak self] predicate in
            self?.rotorResult(for: predicate)
        }]
        // The field places bubbles in its own coordinates, so the host applies no safe area of its
        // own; otherwise every bubble would be drawn offset from where the scroll math puts it.
        shownContent = configuration.contentKey
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        host.view.isOpaque = false
        addChild(host)
        scroll.addSubview(host.view)
        host.didMove(toParent: self)
    }

    @objc private func pressed(_ press: UILongPressGestureRecognizer) {
        switch press.state {
        case .began:
            isHolding = true
            // With no rooms there is nothing to edit.
            guard !configuration.isEditing, configuration.layout.placements.contains(where: { $0.room != nil }) else { return }
            editingFeedback.impactOccurred()
            configuration.beginEditing()
        case .ended, .cancelled, .failed:
            // The bubble's own tap lands as the finger lifts, in either order with this.
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.holdReleaseGrace) { [weak self] in
                self?.isHolding = false
            }
        default:
            break
        }
    }

    /// The hold runs alongside the bubbles' own gestures, which would otherwise keep it from starting.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    /// A hold is under way or has just ended: the tap that ends it is not a tap on the bubble.
    private var isHolding = false
    private static let holdReleaseGrace: TimeInterval = 0.15

    private var content: BubbleFieldContent {
        BubbleFieldContent(layout: configuration.layout, viewport: viewport, canvasSize: hostingSize,
                           transitionNamespace: configuration.transitionNamespace,
                           transitionRoomID: configuration.transitionRoomID,
                           vanishingRoomIDs: configuration.vanishingRoomIDs,
                           unreadCounts: configuration.unreadCounts,
                           intro: configuration.intro,
                           reduceMotion: configuration.reduceMotion,
                           isEditing: configuration.isEditing, beginEditing: configuration.beginEditing,
                           endEditing: { [weak self] in
                               guard let self, !isHolding else { return }
                               configuration.endEditing()
                           },
                           deleteRoom: { [weak self] room in self?.configuration.deleteRoom(room) },
                           addRoom: { [weak self] in
                               guard let self, !isHolding else { return }
                               configuration.addRoom()
                           },
                           openRoom: { [weak self] room in
                               guard let self, !isHolding else { return }
                               configuration.openRoom(room)
                           })
    }

    func update(configuration: BubbleScrollView) {
        isUpdating = true
        defer { isUpdating = false }
        self.configuration = configuration
        guard isViewLoaded else { return }
        updateGeometry()
        refreshContent()
        focusInsertedRoom()
        focusRequestedRoom()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateGeometry()
        focusInsertedRoom()
    }

    /// Rebuilds the field's content when what it draws changed, never for scrolling or resizing alone.
    private func refreshContent() {
        let key = configuration.contentKey
        guard key != shownContent else { return }
        shownContent = key
        host.rootView = content
    }

    private func focusInsertedRoom() {
        guard lastSize != .zero,
              let id = configuration.layout.insertedRoomID, id != focusedRoomID,
              let placement = configuration.layout.placements.first(where: { $0.room?.id == id }) else { return }
        focusedRoomID = id
        scroll.setContentOffset(offset(centeredOn: placement.point, size: lastSize), animated: !configuration.reduceMotion)
        publishViewport()
    }

    /// Glides to the room Home was asked to show, once per request.
    private func focusRequestedRoom() {
        guard configuration.focusRoomID != requestedFocusID else { return }
        requestedFocusID = configuration.focusRoomID
        guard lastSize != .zero, let id = requestedFocusID,
              let placement = configuration.layout.placements.first(where: { $0.room?.id == id }) else { return }
        scroll.setContentOffset(offset(centeredOn: clampedCenter(placement.point), size: lastSize),
                                animated: !configuration.reduceMotion && !configuration.focusJumps)
        publishViewport()
    }

    /// The nearest point to `point` the camera can center on.
    private func clampedCenter(_ point: CGPoint) -> CGPoint {
        let bounds = configuration.layout.cameraBounds(viewportSize: lastSize)
        return CGPoint(x: min(bounds.maxX, max(bounds.minX, point.x)), y: min(bounds.maxY, max(bounds.minY, point.y)))
    }

    /// What the field keeps clear of: the status bar, the home indicator and rounded or notched
    /// edges, from the window. Not SwiftUI's safe area, which also counts Home's empty navigation
    /// bar and would hold pinned Add almost a bar's height lower than the status bar needs. Before
    /// the view has a window there is nothing to keep clear of; the geometry is worked out again
    /// once it has one.
    private var screenInsets: UIEdgeInsets {
        view.window?.safeAreaInsets ?? .zero
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        updateGeometry()
    }

    private func updateGeometry() {
        let size = view.bounds.size
        let usable = view.bounds.inset(by: screenInsets)
        guard size.width > 0, size.height > 0 else { return }
        guard size != lastSize || usable != lastUsableRect || appliedRevision != configuration.layout.revision else { return }
        adjusting = true
        var glideTarget: CGPoint?
        let initial = lastSize == .zero
        let resized = size != lastSize
        // Preserve the world coordinate at the screen center through growth and rotation.
        let worldCenter = CGPoint(x: scroll.contentOffset.x + lastSize.width / 2 - origin.x,
                                  y: scroll.contentOffset.y + lastSize.height / 2 - origin.y)
        lastSize = size
        lastUsableRect = usable
        appliedRevision = configuration.layout.revision
        let cameraBounds = configuration.layout.cameraBounds(viewportSize: size)
        origin = CGPoint(x: size.width / 2 - cameraBounds.minX, y: size.height / 2 - cameraBounds.minY)
        // Move the native host and camera together; SwiftUI never rebases its origin.
        UIView.performWithoutAnimation {
            scroll.frame = view.bounds
            scroll.contentSize = CGSize(width: size.width + cameraBounds.width, height: size.height + cameraBounds.height)
            host.view.frame = CGRect(x: origin.x - hostingSize.width / 2,
                                     y: origin.y - hostingSize.height / 2,
                                     width: hostingSize.width, height: hostingSize.height)
            // A resize while a room is open (a rotation, a fold, a window resize) centers its bubble,
            // so the room closes back into a bubble on screen.
            let openRoomPoint = configuration.transitionRoomID.flatMap { id in
                configuration.layout.placements.first { $0.room?.id == id }?.point
            }
            let requestedCenter = initial ? configuration.layout.addPoint
                : resized ? openRoomPoint ?? worldCenter : worldCenter
            let center = CGPoint(x: min(cameraBounds.maxX, max(cameraBounds.minX, requestedCenter.x)),
                                 y: min(cameraBounds.maxY, max(cameraBounds.minY, requestedCenter.y)))
            // When the field shrinks around the camera without a resize (a deletion leaving few
            // rooms), the camera glides back inside it, so Add slides to the middle while the
            // viewport, with Add's size, follows each frame. The first layout, a resize and Reduce
            // Motion move at once.
            if !initial, !resized, !configuration.reduceMotion,
               hypot(center.x - requestedCenter.x, center.y - requestedCenter.y) > 0.5 {
                scroll.contentOffset = offset(centeredOn: requestedCenter, size: size)
                glideTarget = offset(centeredOn: center, size: size)
            } else {
                scroll.contentOffset = offset(centeredOn: center, size: size)
            }
        }
        refreshContent()
        adjusting = false
        publishViewport()
        if let glideTarget { scroll.setContentOffset(glideTarget, animated: true) }
    }

    private func offset(centeredOn point: CGPoint, size: CGSize) -> CGPoint {
        CGPoint(x: point.x + origin.x - size.width / 2, y: point.y + origin.y - size.height / 2)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !adjusting else { return }
        // Published at once while scrolling, so what is drawn from the visible area (pinned Add,
        // edge sizes) moves in the same frame as the field rather than a frame behind it.
        publishViewport(immediately: !isUpdating)
        tickIfCenterChanged()
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        detent.prepare()
    }

    /// Only the user's own scrolling ticks (dragging, and the coast after letting go), never the
    /// field moving by itself to a new room or after a resize.
    private func tickIfCenterChanged() {
        // The screen's center, the same one bubbles grow toward, so the tick follows the largest bubble.
        let world = CGPoint(x: scroll.contentOffset.x - origin.x + lastSize.width / 2,
                            y: scroll.contentOffset.y - origin.y + lastSize.height / 2)
        let cell = configuration.layout.nearestCell(to: world)
        guard cell != centeredCell else { return }
        let first = centeredCell == nil
        centeredCell = cell
        guard !first, scroll.isTracking || scroll.isDecelerating else { return }
        let now = CACurrentMediaTime()
        guard now - lastDetent >= Self.detentInterval else { return }
        lastDetent = now
        detent.selectionChanged()
        detent.prepare()
    }

    // MARK: Rooms rotor

    private func rotorResult(for predicate: UIAccessibilityCustomRotorSearchPredicate) -> UIAccessibilityCustomRotorItemResult? {
        // Ring by ring outward from Add, each ring clockwise from the top.
        let rooms = configuration.layout.placements.compactMap { placement in
            placement.room.map { (id: $0.id, cell: placement.cell, point: placement.point) }
        }.sorted {
            if $0.cell.ringFromCenter != $1.cell.ringFromCenter { return $0.cell.ringFromCenter < $1.cell.ringFromCenter }
            return Self.clockAngle($0.point) < Self.clockAngle($1.point)
        }
        guard !rooms.isEmpty, lastSize != .zero else { return nil }
        let current = rotorRoomID.flatMap { id in rooms.firstIndex { $0.id == id } }
        let index = predicate.searchDirection == .next ? (current.map { $0 + 1 } ?? 0) : (current.map { $0 - 1 } ?? rooms.count - 1)
        guard rooms.indices.contains(index) else { return nil }
        let target = rooms[index]
        rotorRoomID = target.id
        // VoiceOver moves at once, so the field does too; the bubble is then full size and labeled.
        scroll.setContentOffset(offset(centeredOn: clampedCenter(target.point), size: lastSize), animated: false)
        publishViewport(immediately: true)
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        guard let element = Self.accessibilityElement(identifier: "room-\(target.id.uuidString)", in: host.view) else { return nil }
        return UIAccessibilityCustomRotorItemResult(targetElement: element, targetRange: nil)
    }

    /// Clockwise from twelve o'clock, in radians from 0 to 2π.
    private static func clockAngle(_ point: CGPoint) -> CGFloat {
        let angle = atan2(point.x, -point.y)
        return angle < 0 ? angle + 2 * .pi : angle
    }

    private static func accessibilityElement(identifier: String, in container: NSObject, depth: Int = 0) -> NSObject? {
        // SwiftUI's accessibility nodes answer `accessibilityIdentifier` without declaring the protocol.
        if container.responds(to: #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier)),
           container.value(forKey: "accessibilityIdentifier") as? String == identifier { return container }
        guard depth < 24 else { return nil }
        var children: [Any] = container.accessibilityElements ?? {
            let count = container.accessibilityElementCount()
            guard count != NSNotFound, count > 0 else { return [] }
            return (0..<count).compactMap { container.accessibilityElement(at: $0) }
        }()
        if let view = container as? UIView { children += view.subviews }
        for case let child as NSObject in children {
            if let found = accessibilityElement(identifier: identifier, in: child, depth: depth + 1) { return found }
        }
        return nil
    }

    /// Tells the field what is visible. From layout and representable updates it is deferred to
    /// the next run-loop turn (and coalesced), since SwiftUI may be mid-update.
    private func publishViewport(immediately: Bool = false) {
        if immediately {
            applyViewport()
            return
        }
        guard !notificationScheduled else { return }
        notificationScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.notificationScheduled = false
            self.applyViewport()
        }
    }

    private func applyViewport() {
        let rect = CGRect(x: scroll.contentOffset.x - origin.x, y: scroll.contentOffset.y - origin.y,
                          width: lastSize.width, height: lastSize.height)
        let stickyRect = lastUsableRect.offsetBy(dx: rect.minX, dy: rect.minY)
        if viewport.stickyRect != stickyRect { viewport.stickyRect = stickyRect }
        if viewport.rect != rect { viewport.rect = rect }
    }
}

#endif
