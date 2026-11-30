#if os(iOS)
import SwiftUI

/// A red exclamation mark in a circle beside a message of ours that failed to send, in the free
/// space on the side away from its sender. Tapping it asks with a dialog coming out of it, like
/// Delete Room from the room menu, offering Try Again and Delete. On iPhone the dialog is a popover
/// without Cancel: tapping outside closes it. (Something that can't be on this device says so in
/// its own glass button instead; see `MediaStatusButton`.)
struct MessageStatusBadge: View {
    enum Status: Equatable {
        case failed
    }

    let status: Status
    let message: ChatMessage
    var retry: () -> Void = {}
    var delete: () -> Void = {}
    @State private var isAsking = false
    @ScaledMetric(relativeTo: .title2) private var size: CGFloat = 24

    /// The status a message shows, if any.
    static func status(for message: ChatMessage) -> Status? {
        message.isFailed ? .failed : nil
    }

    /// The space between the badge and the message beside it.
    static let gap: CGFloat = 8

    var body: some View {
        Button { isAsking = true } label: {
            Image(systemName: "exclamationmark.circle.fill")
                .resizable()
                .scaledToFit()
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.red)
                .frame(width: size, height: size)
                // A comfortable target around the small symbol.
                .frame(width: max(44, size), height: max(44, size))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .frame(width: size, height: size)
        .confirmationDialog("Message Not Sent", isPresented: $isAsking, titleVisibility: .visible) {
            Button("Try Again", action: retry)
            Button("Delete", role: .destructive, action: delete)
        } message: {
            Text("It couldn't be delivered. You can try sending it again or delete it.")
        }
        .accessibilityLabel("Not sent")
        .accessibilityHint("Shows options to try again or delete")
    }
}

#if DEBUG
private struct MessageStatusBadgePreview: View {
    var body: some View {
        HStack(spacing: 24) {
            MessageStatusBadge(status: .failed, message: .stored(itemID: 1, isOutgoing: true, text: "Hi", date: .now, isFailed: true))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Badge") { MessageStatusBadgePreview() }
#Preview("Dark") { MessageStatusBadgePreview().preferredColorScheme(.dark) }
#Preview("Large text") { MessageStatusBadgePreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
