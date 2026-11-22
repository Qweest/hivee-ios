#if os(iOS)
import SwiftUI

/// The footer's attachments page: three equal Liquid Glass capsules as tall as the send button,
/// sharing the row's width, left to right for taking a photo with the camera, choosing photos and
/// videos from the library, and choosing a file, each with its symbol and name in a smaller weight. When the names don't fit (larger text, narrow screens), the buttons
/// become circles with just the symbol. Camera opens the camera; Gallery and Files open their pickers.
struct AttachmentButtons: View {
    var camera: () -> Void = {}
    var photos: () -> Void = {}
    var files: () -> Void = {}
    /// The Files button as files sent from it start: where it is on screen, and its corners.
    var filesSourceChanged: (LaunchSource) -> Void = { _ in }
    /// The Gallery button, likewise, for photos.
    var photosSourceChanged: (LaunchSource) -> Void = { _ in }
    /// The Camera button, likewise, for what is taken with the camera.
    var cameraSourceChanged: (LaunchSource) -> Void = { _ in }

    private enum Metrics {
        /// The send button's size.
        static let height: CGFloat = 44
        static let spacing: CGFloat = 12
        static let labelPadding: CGFloat = 16
    }

    var body: some View {
        GlassGroup(spacing: Metrics.spacing) {
            ViewThatFits(in: .horizontal) {
                row(showsTitles: true)
                row(showsTitles: false)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func row(showsTitles: Bool) -> some View {
        HStack(spacing: Metrics.spacing) {
            button("Camera", symbol: "camera", showsTitle: showsTitles, action: camera)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    cameraSourceChanged(LaunchSource(frame: frame, cornerRadius: frame.height / 2, contents: .fill))
                }
            button("Gallery", symbol: "photo.on.rectangle.angled", showsTitle: showsTitles, action: photos)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    photosSourceChanged(LaunchSource(frame: frame, cornerRadius: frame.height / 2, contents: .fill))
                }
            button("Files", symbol: "document", showsTitle: showsTitles, action: files)
                // Capsule or circle, its corners are half its height either way.
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    filesSourceChanged(LaunchSource(frame: frame, cornerRadius: frame.height / 2, contents: .fadeIn))
                }
        }
    }

    @ViewBuilder
    private func button(_ title: String, symbol: String, showsTitle: Bool,
                        action: @escaping () -> Void) -> some View {
        if showsTitle {
            Button(action: action) {
                Label(title, systemImage: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, Metrics.labelPadding)
                    // Each takes an equal share of the row, so all three are the same size.
                    .frame(maxWidth: .infinity, minHeight: Metrics.height)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
        } else {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: Metrics.height, height: Metrics.height)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(title)
        }
    }
}

#if DEBUG
#Preview("Attachment buttons") {
    AttachmentButtons()
        .padding()
        .background(BubbleAppearance.color(index: 4, dark: false))
}

#Preview("Large text") {
    AttachmentButtons()
        .padding()
        .background(BubbleAppearance.color(index: 4, dark: false))
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Dark") {
    AttachmentButtons()
        .padding()
        .background(BubbleAppearance.color(index: 4, dark: true))
        .preferredColorScheme(.dark)
}
#endif

#endif
