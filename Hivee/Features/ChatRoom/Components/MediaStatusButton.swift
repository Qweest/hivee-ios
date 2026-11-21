#if os(iOS)
import SwiftUI

/// The round glass control in the middle of a photo that is not on this device yet. Waiting to be
/// downloaded, it is a download arrow with the photo's size in a small glass pill under it, and
/// tapping it downloads the photo; while the photo downloads, it is the compact glass spinner. The
/// two change in place with a fade.
struct MediaStatusButton: View {
    enum Status: Equatable {
        case download(size: Int64)
        case loading
    }

    let status: Status
    var download: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let spacing: CGFloat = 6
        static let sizePadding = EdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 8)
    }

    var body: some View {
        GlassGroup(spacing: Metrics.spacing) {
            ZStack {
                switch status {
                case .download(let size):
                    VStack(spacing: Metrics.spacing) {
                        Button(action: download) {
                            Image(systemName: "arrow.down")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.primary)
                                .frame(width: GlassActivityIndicator.Size.compact.diameter,
                                       height: GlassActivityIndicator.Size.compact.diameter)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityLabel("Download")
                        Text(FileRow.sizeText(size))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(Metrics.sizePadding)
                            .glassEffect(.regular, in: .capsule)
                            .accessibilityHidden(true)
                    }
                    .transition(.opacity)
                case .loading:
                    GlassActivityIndicator(label: "Downloading", size: .compact)
                        .transition(.opacity)
                }
            }
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: status)
        }
    }
}

#if DEBUG
private struct MediaStatusButtonPreview: View {
    @State private var status = MediaStatusButton.Status.download(size: 2_400_000)

    var body: some View {
        MediaStatusButton(status: status) { status = .loading }
            .frame(width: 240, height: 180)
            .background(LinearGradient(colors: [.orange, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(.rect(cornerRadius: 18))
    }
}

#Preview("Media status") { MediaStatusButtonPreview() }
#Preview("Dark") { MediaStatusButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { MediaStatusButtonPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
