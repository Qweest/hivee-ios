#if os(iOS)
import SwiftUI

/// Matches the plain launch appearance until first startup succeeds. Never shown on reactivation.
struct StartupCoverView: View {
    var body: some View {
        Color(uiColor: .systemBackground)
            .ignoresSafeArea()
            .accessibilityIdentifier("startup-cover")
    }
}

#if DEBUG
#Preview("Startup cover") { StartupCoverView() }
#Preview("Dark, large text", traits: .darkLargeText()) { StartupCoverView() }
#endif
#endif
