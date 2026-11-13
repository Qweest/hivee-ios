#if os(iOS)
import SwiftUI
import UIKit

/// One message: the user's own on the right in the accent color, the other person's on the left
/// in white, or a dark gray in dark appearance. A message that failed to send is washed with red from the bottom.
/// Long-pressing opens the native menu: Copy, Retry for a failed message, and Delete.
struct MessageBubble: View {
    let message: ChatMessage
    var retry: () -> Void = {}
    var delete: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let cornerRadius: CGFloat = 18
        /// Space kept on the other side, so long messages still read as one person's.
        static let oppositeInset: CGFloat = 48
        /// The widest a bubble gets, so lines stay readable on iPad and other wide screens.
        static let maxWidth: CGFloat = 520
        static let failedWash = 0.55
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
    }

    var body: some View {
        HStack(spacing: 0) {
            if message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
            WidthLimit(Metrics.maxWidth) { bubble }
            if !message.isOutgoing { Spacer(minLength: Metrics.oppositeInset) }
        }
    }

    private var bubble: some View {
        Text(message.text)
            .foregroundStyle(message.isOutgoing ? Color.white : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(message.isOutgoing ? Color.accentColor : Color(uiColor: .tertiarySystemBackground), in: shape)
            .overlay {
                // Over the text too, but light enough to keep it readable. Fades in when a
                // message fails while on screen.
                LinearGradient(colors: [.red.opacity(Metrics.failedWash), .red.opacity(0)],
                               startPoint: .bottom, endPoint: .top)
                    .clipShape(shape)
                    .opacity(message.isFailed ? 1 : 0)
                    .animation(Motion.gentle(reduceMotion: reduceMotion), value: message.isFailed)
                    .allowsHitTesting(false)
            }
            .contentShape(.contextMenuPreview, shape)
            .contextMenu {
                Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
                if message.isFailed {
                    Button("Retry", systemImage: "arrow.clockwise", action: retry)
                }
                Button("Delete", systemImage: "trash", role: .destructive, action: delete)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(message.isOutgoing ? "You: \(message.text)" : message.text)
            .accessibilityValue(message.isFailed ? "Not sent" : "")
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

private struct BubblesPreview: View {
    var body: some View {
        VStack(spacing: 8) {
            MessageBubble(message: .stored(itemID: 1, isOutgoing: false, text: "Hey! Are we still on for tonight?", date: previewDate))
            MessageBubble(message: .stored(itemID: 2, isOutgoing: true, text: "Yes 🙌", date: previewDate))
            MessageBubble(message: .stored(itemID: 3, isOutgoing: true, text: "This one has a lot more to say, so it wraps onto several lines and keeps some space on the left.", date: previewDate))
            MessageBubble(message: .stored(itemID: 4, isOutgoing: true, text: "This one didn't send", date: previewDate, isFailed: true))
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Bubbles") { BubblesPreview() }
#Preview("Dark") { BubblesPreview().preferredColorScheme(.dark) }
#Preview("Large text") { BubblesPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
