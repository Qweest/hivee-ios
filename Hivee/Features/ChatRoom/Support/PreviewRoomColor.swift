#if os(iOS) && DEBUG
import SwiftUI

/// A room's color behind a room component's gallery, light or dark as the preview is.
struct PreviewRoomColor: View {
    var index = 4
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        BubbleAppearance.color(index: index, dark: colorScheme == .dark).ignoresSafeArea()
    }
}
#endif
