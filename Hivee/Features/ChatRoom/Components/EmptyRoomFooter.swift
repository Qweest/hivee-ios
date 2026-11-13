#if os(iOS)
import SwiftUI

/// Takes the composer's place once the other person has deleted the room: a short note and a
/// red button that starts the usual deletion, with its confirmation.
struct EmptyRoomFooter: View {
    let deleteRoom: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("No one else is in this room")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(role: .destructive, action: deleteRoom) {
                // Extra side padding widens the button; it grows with the text size.
                Text("Delete Room").padding(.horizontal, 20)
            }
            .deleteButtonStyle()
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
    }
}

private extension View {
    /// A filled red button: tinted glass on iOS 26, a standard prominent button before.
    @ViewBuilder
    func deleteButtonStyle() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent).tint(.red)
        } else {
            buttonStyle(.borderedProminent).tint(.red)
        }
    }
}

#if DEBUG
private struct FooterPreview: View {
    var body: some View {
        VStack {
            Spacer()
            EmptyRoomFooter(deleteRoom: {}).padding(.horizontal, 12).padding(.bottom, 8)
        }
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Footer") { FooterPreview() }
#Preview("Dark") { FooterPreview().preferredColorScheme(.dark) }
#Preview("Large text") { FooterPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
