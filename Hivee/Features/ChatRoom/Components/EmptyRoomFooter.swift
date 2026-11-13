#if os(iOS)
import SwiftUI

/// Takes the composer's place once the other person has deleted the room: a short note on a
/// glass pill, like the room name in the header, and a red button that starts the usual
/// deletion, with its confirmation.
struct EmptyRoomFooter: View {
    let deleteRoom: () -> Void
    /// The button's least width, so it reads as wide whatever the label; it scales with the
    /// text size, and a longer label can still widen it.
    @ScaledMetric(relativeTo: .body) private var buttonWidth: CGFloat = 220

    var body: some View {
        // Zero blend spacing: the pill and the button stay separate glass.
        GlassGroup(spacing: 0) {
            VStack(spacing: 12) {
                Text("No one else is in this room")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .pillSurface()
                Button(role: .destructive, action: deleteRoom) {
                    Label("Delete Room", systemImage: "trash")
                        .frame(minWidth: buttonWidth)
                }
                .deleteButtonStyle()
                .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private extension View {
    /// A glass capsule on iOS 26, a frosted one before, so the text reads on any room color.
    @ViewBuilder
    func pillSurface() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.regularMaterial, in: Capsule())
        }
    }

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
