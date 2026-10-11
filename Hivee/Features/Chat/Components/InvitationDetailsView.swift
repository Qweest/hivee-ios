#if os(iOS)
import SwiftUI
import CoreImage.CIFilterBuiltins

struct InvitationDetailsView: View {
    let state: InvitationPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showError = false

    var body: some View {
        GeometryReader { viewport in
            ZStack {
                switch state {
                case .creating, .joining, .failed:
                    ChatLoadingIndicator(accessibilityLabel: state == .creating ? "Preparing invitation" : "Connecting to your partner")
                case let .waiting(invitation):
                    ScrollView {
                        invitationContent(invitation)
                            .padding(24)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: viewport.size.height)
                    }
                    .transition(.opacity)
                case .connected: EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state)
        .task(id: state) {
            if case .failed = state { showError = true }
        }
        .alert("Couldn’t join chat", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(InvitationPresentation.joinFailureMessage)
        }
        .accessibilityIdentifier("room-invitation")
    }

    @ViewBuilder
    private func invitationContent(_ invitation: InvitationDetails) -> some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 16) { invitationControls(invitation) }
        } else {
            invitationControls(invitation)
        }
    }

    private func invitationControls(_ invitation: InvitationDetails) -> some View {
        VStack(spacing: 20) {
            InvitationQRCode(link: invitation.link)
            if let url = URL(string: invitation.link) {
                shareButton(url).controlSize(.large)
            }
        }
    }

    @ViewBuilder
    private func shareButton(_ url: URL) -> some View {
        if #available(iOS 26, *) {
            ShareLink(item: url) { Label("Share invitation", systemImage: "square.and.arrow.up") }
                .buttonStyle(.glassProminent)
        } else {
            ShareLink(item: url) { Label("Share invitation", systemImage: "square.and.arrow.up") }
                .buttonStyle(.borderedProminent)
        }
    }
}

private struct InvitationQRCode: View {
    let link: String
    @State private var image: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var showsPlaceholder = false

    var body: some View {
        glassCard
            .task(id: link) {
                image = nil
                guard !showsPlaceholder else { return }
                await generateImage()
            }
    }

    @ViewBuilder
    private var glassCard: some View {
        if #available(iOS 26, *) {
            code.padding(12).glassEffect(.regular, in: .rect(cornerRadius: 36))
        } else {
            code.padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36))
        }
    }

    private var code: some View {
        Image(uiImage: image ?? QRCodeImages.placeholder)
            .interpolation(.none).resizable().scaledToFit()
            .blur(radius: image == nil ? 14 : 0)
            .accessibilityLabel(image == nil ? "Preparing QR code" : "Chat invitation QR code")
            .frame(width: 196, height: 196)
            .clipped()
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 24))
    }

    private func generateImage() async {
        let value = link
        let result = await Task.detached(priority: .userInitiated) {
            QRCodeImages.make(value)
        }.value
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) { image = result }
    }
}

/// Cached placeholder and a single shared rendering context; no per-frame QR generation.
nonisolated private enum QRCodeImages {
    static let context = CIContext()
    static let placeholder = make("hivee-placeholder-not-an-invitation") ?? UIImage()

    static func make(_ value: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let image = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

#if DEBUG
#Preview {
    InvitationDetailsView(state: .waiting(InvitationDetails(link: "https://simplex.chat")))
}

#Preview("Loading") { InvitationDetailsView(state: .creating) }
#Preview("Joining") { InvitationDetailsView(state: .joining) }
#Preview("Joining error") { InvitationDetailsView(state: .failed(InvitationPresentation.joinFailureMessage)) }
#Preview("QR placeholder") { InvitationQRCode(link: "hivee://invite", showsPlaceholder: true) }

#endif

#endif
