#if os(iOS)
import SwiftUI
import UIKit

/// A link's preview inside a text bubble, under the text: the page's picture if the message has
/// one, its title, and the site's name. On a received message all of it was written by the sender's
/// app, so the site's name is taken from the address the card opens rather than from the preview,
/// and tapping the card opens that address like a tapped link (through the environment's `openURL`).
struct LinkPreviewCard: View {
    let preview: LinkPreview
    /// The page the card opens and names.
    let target: URL
    let isOutgoing: Bool
    @State private var image: UIImage?
    @Environment(\.openURL) private var openURL

    enum Metrics {
        /// The widest a card gets, the same as a photo.
        static let maxWidth: CGFloat = MediaContent.Metrics.maxWidth
        /// Between the text and the card.
        static let gap: CGFloat = 8
        static let cornerRadius: CGFloat = 10
        static let padding: CGFloat = 10
        /// The picture's proportions are kept within these, cropping what is beyond: a square icon
        /// doesn't make a tall card, and a banner keeps some height.
        static let aspectRange: ClosedRange<Double> = 1.4...2.4
        /// How strongly the bubble's text color tints the card behind its words.
        static let fillOpacity: Double = 0.12
        static let siteOpacity: Double = 0.7
    }

    init(preview: LinkPreview, target: URL, isOutgoing: Bool) {
        self.preview = preview
        self.target = target
        self.isOutgoing = isOutgoing
        // Decoded once, when the row is made, so a row recreated while scrolling never blinks.
        _image = State(initialValue: preview.image.flatMap(UIImage.init(data:)))
    }

    var body: some View {
        Button { openURL(target) } label: {
            VStack(alignment: .leading, spacing: 0) {
                if let image {
                    Color.clear
                        .aspectRatio(min(max(preview.aspectRatio, Metrics.aspectRange.lowerBound), Metrics.aspectRange.upperBound),
                                     contentMode: .fit)
                        .overlay { Image(uiImage: image).resizable().scaledToFill() }
                        .clipped()
                }
                VStack(alignment: .leading, spacing: 2) {
                    if !preview.title.isEmpty {
                        Text(preview.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                    }
                    Text(MessageLinks.siteName(of: target))
                        .font(.caption)
                        .lineLimit(1)
                        .opacity(Metrics.siteOpacity)
                }
                .multilineTextAlignment(.leading)
                .padding(Metrics.padding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(MessageBubble.textColor(isOutgoing: isOutgoing).opacity(Metrics.fillOpacity))
            .clipShape(.rect(cornerRadius: Metrics.cornerRadius))
            .contentShape(.rect(cornerRadius: Metrics.cornerRadius))
        }
        .buttonStyle(.plain)
    }
}
#endif
