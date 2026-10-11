#if os(iOS)
import SwiftUI

struct ChatLoadingIndicator: View {
    let accessibilityLabel: String

    @ViewBuilder var body: some View {
        if #available(iOS 26, *) {
            indicator.glassEffect(.regular, in: .rect(cornerRadius: 20))
        } else {
            indicator.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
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
