#if os(iOS)
import SwiftUI
import Combine
import UIKit

/// One viewport publisher for the whole field, never one geometry observer per bubble.
final class BubbleViewport: ObservableObject {
    @Published var rect: CGRect = .zero
    @Published var stickyRect: CGRect = .zero
}

private final class BubbleUIScrollView: UIScrollView {
    // SwiftUI buttons must relinquish a touch when the native pan recognizer begins.
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

struct BubbleScrollView: UIViewControllerRepresentable {
    let layout: HoneycombLayout
    let transitionNamespace: Namespace.ID
    let transitionRoomID: UUID?
    let vanishingRoomIDs: Set<UUID>
    let unreadCounts: [UUID: Int]
    let intro: HomeIntro
    let reduceMotion: Bool
    let addRoom: () -> Void
    let openRoom: (Room) -> Void

    func makeUIViewController(context: Context) -> BubbleScrollController {
        BubbleScrollController(configuration: self)
    }

    func updateUIViewController(_ controller: BubbleScrollController, context: Context) {
        controller.update(configuration: self)
    }
}

final class BubbleScrollController: UIViewController, UIScrollViewDelegate {
    private var configuration: BubbleScrollView
    private let scroll = BubbleUIScrollView()
    private let viewport = BubbleViewport()
    private var host: UIHostingController<BubbleFieldContent>!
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
    /// A light tick each time another bubble comes to the middle of the screen while the user
    /// scrolls, like the Digital Crown's detents on Apple Watch or a picker wheel on iPhone.
    private let detent = UISelectionFeedbackGenerator()
    private var centeredCell: HoneycombCell?
    private var lastDetent: TimeInterval = 0
    /// Ticks closer together than this are skipped, so a hard fling taps rather than buzzes.
    private static let detentInterval: TimeInterval = 0.04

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
        scroll.isDirectionalLockEnabled = false
        scroll.alwaysBounceHorizontal = true
        scroll.alwaysBounceVertical = true
        // Tapping the status bar would fling the field to its top edge; Home stays where it is.
        scroll.scrollsToTop = false
        scroll.canCancelContentTouches = true
        scroll.delaysContentTouches = true
        scroll.backgroundColor = .clear
        view.addSubview(scroll)
        host = UIHostingController(rootView: content)
        // The field places bubbles in its own coordinates. Left on, the host's safe area (status
        // bar and empty navigation bar above, home indicator below) centered the whole field in
        // what remained, drawing every bubble 41 points below where the scroll math put it, so
        // pinned Add sat that much too low at the top and past its spot at the bottom.
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        host.view.isOpaque = false
        addChild(host)
        scroll.addSubview(host.view)
        host.didMove(toParent: self)
    }

    private var content: BubbleFieldContent {
        BubbleFieldContent(layout: configuration.layout, viewport: viewport, canvasSize: hostingSize,
                           transitionNamespace: configuration.transitionNamespace,
                           transitionRoomID: configuration.transitionRoomID,
                           vanishingRoomIDs: configuration.vanishingRoomIDs,
                           unreadCounts: configuration.unreadCounts,
                           intro: configuration.intro,
                           reduceMotion: configuration.reduceMotion, addRoom: configuration.addRoom,
                           openRoom: configuration.openRoom)
    }

    func update(configuration: BubbleScrollView) {
        isUpdating = true
        defer { isUpdating = false }
        let needsContent = configuration.layout.revision != self.configuration.layout.revision
            || configuration.layout.detailsVersion != self.configuration.layout.detailsVersion
            || configuration.reduceMotion != self.configuration.reduceMotion
            || configuration.transitionRoomID != self.configuration.transitionRoomID
            || configuration.vanishingRoomIDs != self.configuration.vanishingRoomIDs
            || configuration.unreadCounts != self.configuration.unreadCounts
            || configuration.intro != self.configuration.intro
        self.configuration = configuration
        guard isViewLoaded else { return }
        let geometryChanged = updateGeometry()
        if needsContent && !geometryChanged { host.rootView = content }
        focusInsertedRoom()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateGeometry()
        focusInsertedRoom()
    }

    private func focusInsertedRoom() {
        guard lastSize != .zero,
              let id = configuration.layout.insertedRoomID, id != focusedRoomID,
              let placement = configuration.layout.placements.first(where: { $0.room?.id == id }) else { return }
        focusedRoomID = id
        scroll.setContentOffset(offset(centeredOn: placement.point, size: lastSize), animated: !configuration.reduceMotion)
        publishViewport()
    }

    /// What the field keeps clear of: the status bar, the home indicator and rounded or notched
    /// edges, from the window. Not SwiftUI's safe area, which also counts Home's empty navigation
    /// bar and pinned Add almost a bar's height lower than the status bar needs. Before the view
    /// has a window there is nothing to keep clear of; the geometry is worked out again once it
    /// has one.
    private var screenInsets: UIEdgeInsets {
        view.window?.safeAreaInsets ?? .zero
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        updateGeometry()
    }

    @discardableResult
    private func updateGeometry() -> Bool {
        let size = view.bounds.size
        let usable = view.bounds.inset(by: screenInsets)
        guard size.width > 0, size.height > 0 else { return false }
        guard size != lastSize || usable != lastUsableRect || appliedRevision != configuration.layout.revision else { return false }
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
            let requestedCenter = initial ? configuration.layout.addPoint : worldCenter
            let center = CGPoint(x: min(cameraBounds.maxX, max(cameraBounds.minX, requestedCenter.x)),
                                 y: min(cameraBounds.maxY, max(cameraBounds.minY, requestedCenter.y)))
            // When the field shrinks around the camera (a deletion leaving few rooms), the camera
            // is pulled back inside it. That used to happen in one frame, so the Add button jumped
            // to the middle; it now scrolls there, and the viewport, with Add's size, follows each
            // frame. The first layout, a rotation or resize, and Reduce Motion still move at once.
            if !initial, !resized, !configuration.reduceMotion,
               hypot(center.x - requestedCenter.x, center.y - requestedCenter.y) > 0.5 {
                scroll.contentOffset = offset(centeredOn: requestedCenter, size: size)
                glideTarget = offset(centeredOn: center, size: size)
            } else {
                scroll.contentOffset = offset(centeredOn: center, size: size)
            }
        }
        host.rootView = content
        adjusting = false
        publishViewport()
        if let glideTarget { scroll.setContentOffset(glideTarget, animated: true) }
        return true
    }

    private func offset(centeredOn point: CGPoint, size: CGSize) -> CGPoint {
        CGPoint(x: point.x + origin.x - size.width / 2, y: point.y + origin.y - size.height / 2)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !adjusting else { return }
        // Published at once while scrolling, so what is drawn from the visible area (pinned Add,
        // edge sizes) moves in the same frame as the field. Deferred to the next turn, pinned Add
        // was drawn one frame behind the field on every frame of a drag and snapped back,
        // jittering about a frame's travel.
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
        guard let cell = configuration.layout.nearestCell(to: world), cell != centeredCell else { return }
        let first = centeredCell == nil
        centeredCell = cell
        guard !first, scroll.isTracking || scroll.isDecelerating else { return }
        let now = CACurrentMediaTime()
        guard now - lastDetent >= Self.detentInterval else { return }
        lastDetent = now
        detent.selectionChanged()
        detent.prepare()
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
