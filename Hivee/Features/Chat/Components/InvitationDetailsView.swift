#if os(iOS)
import SwiftUI
import CoreImage.CIFilterBuiltins

struct InvitationDetailsView: View {
    let state: InvitationPresentation
    let retry: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showError = false

    var body: some View {
        GeometryReader { viewport in
            ZStack {
                switch state {
                case .creating, .joining, .failed:
                    ProgressView()
                        .controlSize(.large)
                        .accessibilityLabel(state == .joining ? "Connecting to your partner" : "Preparing invitation")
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
        .alert("Connection needs attention", isPresented: $showError) {
            Button("Try again", action: retry)
            Button("Cancel", role: .cancel) {}
        } message: {
            if case let .failed(message) = state { Text(message) }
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

    var body: some View {
        glassCard
            .task(id: link) { await generateImage() }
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
        Group {
            if let image {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                    .accessibilityLabel("Chat invitation QR code")
            } else {
                ProgressView().accessibilityLabel("Generating QR code")
            }
        }
        .frame(width: 196, height: 196)
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
    }

    private func generateImage() async {
        let value = link
        let result = await Task.detached(priority: .userInitiated) {
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data(value.utf8)
            filter.correctionLevel = "M"
            guard let output = filter.outputImage,
                  let cgImage = CIContext().createCGImage(output.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
                                                         from: output.extent.applying(CGAffineTransform(scaleX: 8, y: 8))) else { return Optional<UIImage>.none }
            return UIImage(cgImage: cgImage)
        }.value
        guard !Task.isCancelled else { return }
        image = result
    }
}

#if DEBUG
#Preview {
    InvitationDetailsView(state: .waiting(InvitationDetails(link: "https://simplex.chat")), retry: {})
}

#Preview("Loading") { InvitationDetailsView(state: .creating, retry: {}) }
#Preview("Joining") { InvitationDetailsView(state: .joining, retry: {}) }
#Preview("Error") { InvitationDetailsView(state: .failed("Invitation could not be prepared."), retry: {}) }

#endif

#endif
