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
    let safeAreaInsets: EdgeInsets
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
    private var focusedRoomID: UUID?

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
        let needsContent = configuration.layout.revision != self.configuration.layout.revision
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
        let point = placement.point
        scroll.setContentOffset(CGPoint(x: point.x + origin.x - lastSize.width / 2,
                                        y: point.y + origin.y - lastSize.height / 2),
                                animated: !configuration.reduceMotion)
        publishViewport()
    }

    @discardableResult
    private func updateGeometry() -> Bool {
        let size = view.bounds.size
        let insets = configuration.safeAreaInsets
        let usable = view.bounds.inset(by: UIEdgeInsets(top: insets.top, left: insets.leading,
                                                      bottom: insets.bottom, right: insets.trailing))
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
        publishViewport()
    }

    private func publishViewport() {
        // Defer out of representable updates; coalesce callbacks to one per run-loop turn.
        guard !notificationScheduled else { return }
        notificationScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.notificationScheduled = false
            let rect = CGRect(x: self.scroll.contentOffset.x - self.origin.x,
                              y: self.scroll.contentOffset.y - self.origin.y,
                              width: self.lastSize.width, height: self.lastSize.height)
            let stickyRect = self.lastUsableRect.offsetBy(dx: rect.minX, dy: rect.minY)
            if self.viewport.stickyRect != stickyRect { self.viewport.stickyRect = stickyRect }
            if self.viewport.rect != rect { self.viewport.rect = rect }
        }
    }
}

#endif
