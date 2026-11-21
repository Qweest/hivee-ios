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
/// Home Screen's pages. The system's page dots at the bottom say which one is showing; they take
/// no touches. The room opens on the message composer. Attachments and voice are placeholders for
/// now.
struct FooterPages<Composer: View>: View {
    @Binding var mode: FooterMode
    @ViewBuilder let composer: Composer
    /// The page scrolled to, kept in step with `mode` both ways.
    @State private var page: FooterMode? = .text
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal) {
            // Pages are aligned at the bottom, where the one-line composer sits, so a growing
            // message does not move the other pages' content as it goes by.
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(FooterMode.allCases) { page in
                    content(for: page)
                        .padding(.horizontal, FooterPagesMetrics.horizontalPadding)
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
        .overlay(alignment: .bottom) {
            PageDots(count: FooterMode.allCases.count, current: (page ?? mode).rawValue)
                .frame(height: FooterPagesMetrics.dotsHeight)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Bar mode")
                .accessibilityValue(mode.name)
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 1 : -1
                    if let next = FooterMode(rawValue: mode.rawValue + step) { mode = next }
                }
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
        case .attachments: placeholder("Attachments")
        case .text: composer
        case .voice: placeholder("Voice recording")
        }
    }

    private func placeholder(_ title: String) -> some View {
        Text(title)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: FooterPagesMetrics.placeholderHeight)
    }
}

private enum FooterPagesMetrics {
    static let horizontalPadding: CGFloat = 12
    static let topPadding: CGFloat = 16
    /// Room under the pages for the dots; the bar is this much taller than the composer alone.
    static let dotsHeight: CGFloat = 26
    static let placeholderHeight: CGFloat = 44
}

/// The system page dots, for show only: touches and VoiceOver are handled by the SwiftUI view
/// around them.
private struct PageDots: UIViewRepresentable {
    let count: Int
    let current: Int

    func makeUIView(context: Context) -> UIPageControl {
        let control = UIPageControl()
        control.numberOfPages = count
        control.hidesForSinglePage = false
        control.isUserInteractionEnabled = false
        control.accessibilityElementsHidden = true
        return control
    }

    func updateUIView(_ control: UIPageControl, context: Context) {
        control.currentPage = current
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
