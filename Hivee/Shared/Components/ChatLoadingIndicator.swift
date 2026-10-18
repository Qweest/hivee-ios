#if os(iOS)
import SwiftUI

struct ChatLoadingIndicator: View {
    let accessibilityLabel: String

    @ViewBuilder var body: some View {
        if #available(iOS 26, *) {
            indicator.glassEffect(.regular, in: .circle)
        } else {
            indicator.background(.regularMaterial, in: Circle())
        }
    }

    private var indicator: some View {
        ProgressView()
            .controlSize(.large)
            .frame(width: 64, height: 64)
            .accessibilityLabel(accessibilityLabel)
    }
}
#endif
