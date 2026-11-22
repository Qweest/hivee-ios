#if os(iOS)
import SwiftUI
import UIKit

/// What the room's bottom bar is for, left to right: adding attachments, writing a message, or
/// recording a voice message.
enum FooterMode: Int, CaseIterable, Identifiable {
    case attachments, text, voice

    var id: Self { self }

    /// The mode's name, as VoiceOver reads it.
    var name: String {
        switch self {
        case .attachments: "Attachments"
        case .text: "Message"
        case .voice: "Voice message"
        }
    }
}

/// The bar's modes side by side, one showing at a time. Dragging sideways anywhere on the bar,
/// the message field and send button included, pages between them, snapping to each like the
/// Home Screen's pages. The system's page dots at the bottom say which one is showing, and tapping
/// them moves to the next page on that side, as on the Home Screen. The room opens on the message
/// composer. The attachments page has its buttons; the voice page listens while it shows. On wide screens
/// the bar and its pages still span the screen, and each page's controls are centered.
struct FooterPages<Composer: View>: View {
    @Binding var mode: FooterMode
    /// Opens the camera.
    var camera: () -> Void = {}
    /// The Camera button's place, for what is taken with it to start there.
    var cameraSourceChanged: (LaunchSource) -> Void = { _ in }
    /// Opens the file picker.
    var files: () -> Void = {}
    /// The Files button's place, for files sent from it to start there.
    var filesSourceChanged: (LaunchSource) -> Void = { _ in }
    /// Opens the photo picker.
    var photos: () -> Void = {}
    /// The Gallery button's place, for photos sent from it to start there.
    var photosSourceChanged: (LaunchSource) -> Void = { _ in }
    /// Sends a voice message recorded on the voice page.
    var sendVoice: (PickedVoice) -> Void = { _ in }
    /// The voice page's Send button's place, for voice messages to start there.
    var voiceSourceChanged: (LaunchSource) -> Void = { _ in }
    @ViewBuilder let composer: Composer
    /// The page scrolled to, kept in step with `mode` both ways.
    @State private var page: FooterMode? = .text
    /// More than half of the voice page is in view, mid-swipe or settling: it listens from then,
    /// rather than once the bar has settled on it, so words spoken while swiping in are kept.
    @State private var voiceInView = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.barSideInsets) private var sideInsets

    var body: some View {
        ScrollViewReader { proxy in
            pages
                // A new width (rotation, the iPhone Duo opening or closing) resizes the pages but
                // keeps the old scroll offset, leaving the bar between two pages; it goes back to
                // the page showing.
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in
                    var snap = Transaction(animation: nil)
                    snap.disablesAnimations = true
                    withTransaction(snap) { proxy.scrollTo(mode) }
                }
        }
    }

    private var pages: some View {
        ScrollView(.horizontal) {
            // Pages are aligned at the bottom, where the one-line composer sits, so a growing
            // message does not move the other pages' content as it goes by.
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(FooterMode.allCases) { page in
                    // Each page spans the bar, so it can be swiped anywhere, with its controls
                    // centered at the room's readable width on wide screens.
                    content(for: page)
                        .frame(maxWidth: ReadableWidth.max)
                        .padding(.horizontal, FooterPagesMetrics.horizontalPadding)
                        // Clear of the side safe areas, while the page itself still spans them.
                        .padding(.leading, sideInsets.leading)
                        .padding(.trailing, sideInsets.trailing)
                        .containerRelativeFrame(.horizontal)
                        .id(page)
                }
            }
            .scrollTargetLayout()
            // Inside the scrolling area, so the glass's edges and shadows have room and are not
            // clipped by it.
            .padding(.top, FooterPagesMetrics.topPadding)
            .padding(.bottom, FooterPagesMetrics.dotsHeight)
        }
        .scrollTargetBehavior(.paging)
        // The starting page: the position binding alone does not scroll there on first layout.
        .defaultScrollAnchor(.center, for: .initialOffset)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        // A touch during a page change stops it, and the bar settles on whichever page is nearest,
        // without telling the position binding. Once it rests, the mode follows where it is.
        .onScrollPhaseChange { _, phase, context in
            let geometry = context.geometry
            guard phase == .idle, geometry.containerSize.width > 0 else { return }
            let position = geometry.contentOffset.x / geometry.containerSize.width
            if let resting = FooterMode(rawValue: Int(position.rounded())), resting != mode {
                page = resting
                mode = resting
            }
        }
        // Past halfway, paging settles on the voice page unless the swipe turns back. The dots'
        // spring overshoots the composer by far less than half a page, so it never counts.
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.containerSize.width > 0
                && geometry.contentOffset.x / geometry.containerSize.width > Double(FooterMode.voice.rawValue) - 0.5
        } action: { _, inView in
            voiceInView = inView
        }
        .overlay(alignment: .bottom) {
            PageDots(count: FooterMode.allCases.count, current: (page ?? mode).rawValue) { index in
                if let tapped = FooterMode(rawValue: index) { mode = tapped }
            }
                .frame(height: FooterPagesMetrics.dotsHeight)
                .accessibilityElement()
                .accessibilityLabel("Bar mode")
                .accessibilityValue(mode.name)
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 1 : -1
                    if let next = FooterMode(rawValue: mode.rawValue + step) { mode = next }
                }
                // Centered under the controls, clear of the side safe areas.
                .frame(maxWidth: .infinity)
                .padding(.leading, sideInsets.leading)
                .padding(.trailing, sideInsets.trailing)
        }
        .onChange(of: page) { _, page in
            if let page, page != mode { mode = page }
        }
        .onChange(of: mode) { _, mode in
            guard page != mode else { return }
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) { page = mode }
        }
    }

    @ViewBuilder
    private func content(for page: FooterMode) -> some View {
        switch page {
        case .attachments: AttachmentButtons(camera: camera, photos: photos, files: files,
                                             filesSourceChanged: filesSourceChanged, photosSourceChanged: photosSourceChanged,
                                             cameraSourceChanged: cameraSourceChanged)
        case .text: composer
        case .voice: VoicePage(isShowing: mode == .voice || voiceInView, send: sendVoice, sourceChanged: voiceSourceChanged)
        }
    }
}

extension EnvironmentValues {
    /// The side safe areas under the room's bottom bar, which spans the screen without safe areas
    /// of its own; its pages keep their controls inside them.
    @Entry var barSideInsets = EdgeInsets()
}

private enum FooterPagesMetrics {
    static let horizontalPadding: CGFloat = 12
    static let topPadding: CGFloat = 16
    /// Room under the pages for the dots; the bar is this much taller than the composer alone.
    static let dotsHeight: CGFloat = 26
}

/// The system page dots. Tapping them, or scrubbing along them, picks a page the system's way;
/// VoiceOver is handled by the SwiftUI view around them.
private struct PageDots: UIViewRepresentable {
    let count: Int
    let current: Int
    let select: (Int) -> Void

    func makeUIView(context: Context) -> UIPageControl {
        let control = UIPageControl()
        control.numberOfPages = count
        control.hidesForSinglePage = false
        control.accessibilityElementsHidden = true
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return control
    }

    func updateUIView(_ control: UIPageControl, context: Context) {
        context.coordinator.select = select
        control.currentPage = current
    }

    /// As wide as the dots themselves, so only they respond to touch and the rest of the strip
    /// under the bar doesn't change pages.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView control: UIPageControl, context: Context) -> CGSize? {
        CGSize(width: control.intrinsicContentSize.width,
               height: proposal.height ?? control.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(select: select) }

    final class Coordinator: NSObject {
        var select: (Int) -> Void

        init(select: @escaping (Int) -> Void) { self.select = select }

        @objc func changed(_ control: UIPageControl) { select(control.currentPage) }
    }
}

#if DEBUG
private struct FooterPagesPreview: View {
    @State private var mode = FooterMode.text
    @State private var isFocused = false

    var body: some View {
        VStack {
            Spacer()
            FooterPages(mode: $mode) { MessageComposer(isFocused: $isFocused) }
        }
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Footer pages") { FooterPagesPreview() }
#Preview("Dark") { FooterPagesPreview().preferredColorScheme(.dark) }
#Preview("Large text") { FooterPagesPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
