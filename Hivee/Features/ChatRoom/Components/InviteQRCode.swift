#if os(iOS)
import SwiftUI

/// The invite link as a QR code in a glass card: black on a white plate so scanners get full
/// contrast whatever the room color or glass behind it.
struct InviteQRCode: View {
    let url: URL
    @State private var image: CGImage?

    private enum Metrics {
        static let side: CGFloat = 220
        static let plateInset: CGFloat = 12
        static let glassInset: CGFloat = 10
        static let cardCornerRadius: CGFloat = 36
        /// Concentric with the glass card around it.
        static let plateCornerRadius: CGFloat = cardCornerRadius - glassInset
    }

    init(url: URL) {
        self.url = url
        // Drawn up front so the card appears with its code, not a blank plate.
        _image = State(initialValue: QRCodeImage.make(for: url.absoluteString))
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
        .padding(Metrics.glassInset)
        .glassCard(cornerRadius: Metrics.cardCornerRadius)
        .accessibilityElement()
        .accessibilityLabel("Invite QR code")
        .accessibilityAddTraits(.isImage)
        .task(id: url) { image = QRCodeImage.make(for: url.absoluteString) }
    }
}

private extension View {
    func glassCard(cornerRadius: CGFloat) -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}

#if DEBUG
/// A short link, then a long full one, which makes a denser code.
struct InviteQRCodeGallery: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                InviteQRCode(url: InviteLink.shareURL(for: "https://smp.example/i#short-link-token"))
                InviteQRCode(url: InviteLink.shareURL(for: "simplex:/invitation#/?v=2-7&smp=" + String(repeating: "x", count: 400)))
            }
            .padding()
        }
        .background(.teal)
    }
}

#Preview("Short and full link") { InviteQRCodeGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { InviteQRCodeGallery() }
#endif

#endif
