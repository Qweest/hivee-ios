#if os(iOS) && DEBUG
import SwiftUI

/// Dark mode at a large accessibility text size: the one variant each screen and gallery keeps as
/// a preview of its own. Other combinations come from the canvas's Variants or the catalog's menu.
struct DarkLargeText: PreviewModifier {
    var size: DynamicTypeSize

    func body(content: Content, context: Void) -> some View {
        content
            .preferredColorScheme(.dark)
            .dynamicTypeSize(size)
    }
}

extension PreviewTrait where T == Preview.ViewTraits {
    static func darkLargeText(_ size: DynamicTypeSize = .accessibility3) -> Self {
        .modifier(DarkLargeText(size: size))
    }
}
#endif
