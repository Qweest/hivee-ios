#if os(iOS)
import SwiftUI

/// The invite link as a QR code, black on a white plate so scanners get full contrast
/// whatever the room color or glass behind it.
struct InviteQRCode: View {
    let url: URL
    @State private var image: CGImage?

    private enum Metrics {
        static let side: CGFloat = 220
        static let plateInset: CGFloat = 12
        /// Concentric with the glass card around it.
        static let plateCornerRadius: CGFloat = 26
    }

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .interpolation(.none)
                    .resizable()
            } else {
                Color.white
            }
        }
        .frame(width: Metrics.side, height: Metrics.side)
        .padding(Metrics.plateInset)
        .background(.white, in: RoundedRectangle(cornerRadius: Metrics.plateCornerRadius, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("Invite QR code")
        .accessibilityAddTraits(.isImage)
        .task(id: url) { image = QRCodeImage.make(for: url.absoluteString) }
    }
}

#if DEBUG
#Preview("Short link") {
    InviteQRCode(url: InviteLink.shareURL(for: "https://smp.example/i#short-link-token"))
        .padding()
        .background(.teal)
}

#Preview("Full link") {
    InviteQRCode(url: InviteLink.shareURL(for: "simplex:/invitation#/?v=2-7&smp=" + String(repeating: "x", count: 400)))
        .padding()
        .background(.teal)
        .preferredColorScheme(.dark)
}
#endif

#endif
