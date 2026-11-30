#if os(iOS)
import SwiftUI

/// A round symbol beside a message that needs attention, in the free space on the side away from
/// its sender: a red exclamation mark on one of ours that failed to send, a gray question mark on a
/// file, photo, video or voice message that can't be on this device. Tapping it asks with a dialog
/// coming out of it, like Delete Room from the room menu: a failed message offers Try Again and
/// Delete; an unavailable one says why, with OK. On iPhone the dialog is a popover without Cancel:
/// tapping outside closes it.
struct MessageStatusBadge: View {
    enum Status: Equatable {
        case failed
        case unavailable
    }

    let status: Status
    let message: ChatMessage
    var retry: () -> Void = {}
    var delete: () -> Void = {}
    @State private var isAsking = false
    @ScaledMetric(relativeTo: .title2) private var size: CGFloat = 24

    /// The status a message shows, if any: a failure first, since it can be retried.
    static func status(for message: ChatMessage) -> Status? {
        if message.isFailed { return .failed }
        if message.file?.state == .unavailable { return .unavailable }
        return nil
    }

    /// The space between the badge and the message beside it.
    static let gap: CGFloat = 8

    var body: some View {
        Button { isAsking = true } label: {
            Image(systemName: status == .failed ? "exclamationmark.circle.fill" : "questionmark.circle.fill")
                .resizable()
                .scaledToFit()
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, status == .failed ? Color.red : Color(white: 0.55))
                .frame(width: size, height: size)
                // A comfortable target around the small symbol.
                .frame(width: max(44, size), height: max(44, size))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .frame(width: size, height: size)
        .confirmationDialog(title, isPresented: $isAsking, titleVisibility: .visible) {
            switch status {
            case .failed:
                Button("Try Again", action: retry)
                Button("Delete", role: .destructive, action: delete)
            case .unavailable:
                Button("OK") {}
            }
        } message: {
            Text(explanation)
        }
        .accessibilityLabel(status == .failed ? "Not sent" : "Unavailable")
        .accessibilityHint(status == .failed ? "Shows options to try again or delete" : "Explains why")
    }

    private var title: String {
        switch status {
        case .failed: "Message Not Sent"
        case .unavailable: "\(noun.capitalized(with: nil)) Unavailable"
        }
    }

    private var noun: String {
        if message.file?.voice != nil { return "voice message" }
        return switch message.file?.media?.kind {
        case .photo: "photo"
        case .video: "video"
        case nil: "file"
        }
    }

    private var explanation: String {
        switch status {
        case .failed:
            return "It couldn't be delivered. You can try sending it again or delete it."
        case .unavailable:
            return "This \(noun) is no longer available."
        }
    }
}

#if DEBUG
private struct MessageStatusBadgePreview: View {
    var body: some View {
        HStack(spacing: 24) {
            MessageStatusBadge(status: .failed, message: .stored(itemID: 1, isOutgoing: true, text: "Hi", date: .now, isFailed: true))
            MessageStatusBadge(status: .unavailable, message: .stored(itemID: 2, isOutgoing: false, text: "", date: .now,
                                                                       file: FileAttachment(fileID: 1, name: "a.pdf", size: 1, state: .unavailable)))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Badges") { MessageStatusBadgePreview() }
#Preview("Dark") { MessageStatusBadgePreview().preferredColorScheme(.dark) }
#Preview("Large text") { MessageStatusBadgePreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
