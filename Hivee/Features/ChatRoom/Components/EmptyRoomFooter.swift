#if os(iOS)
import SwiftUI

/// Takes the composer's place once the other person has deleted the room: a red button that
/// starts the usual deletion, with its confirmation. The conversation itself ends with
/// "Left the room".
struct EmptyRoomFooter: View {
    let deleteRoom: () -> Void

    var body: some View {
        // Sized like the invite's share button: its label's natural width, large.
        Button("Delete Room", systemImage: "trash", role: .destructive, action: deleteRoom)
            .deleteButtonStyle()
            .controlSize(.large)
            .frame(maxWidth: .infinity)
    }
}

private extension View {
    /// A filled red button in tinted glass.
    func deleteButtonStyle() -> some View {
        buttonStyle(.glassProminent).tint(.red)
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
