#if os(iOS)
import SwiftUI
import UIKit

/// Shared room identity, independent of button behavior and navigation.
struct RoomAvatar: View {
    @Environment(\.colorScheme) private var colorScheme
    let room: Room
    let diameter: CGFloat

    private static let photoCache: NSCache<NSData, UIImage> = {
        let cache = NSCache<NSData, UIImage>()
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    private var photo: UIImage? {
        guard let data = room.photo else { return nil }
        let key = data as NSData
        if let cached = Self.photoCache.object(forKey: key) { return cached }
        guard let image = UIImage(data: data) else { return nil }
        Self.photoCache.setObject(image, forKey: key,
                                  cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return image
    }

    var body: some View {
        Circle()
            .fill(BubbleAppearance.gradient(index: room.paletteIndex, dark: colorScheme == .dark))
            .overlay {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text(room.emoji)
                        .font(.system(size: diameter * BubbleMetrics.roomEmojiSize / BubbleMetrics.diameter))
                }
            }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
            .contentShape(Circle())
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Photo and emoji") {
    let fixture = Room.fixtures(count: 1)[0]
    // A local PNG exercises the same decoding/cropping path as a future selected photo.
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 120))
    let photo = renderer.image { context in
        UIColor.systemTeal.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 200, height: 120))
        UIColor.systemOrange.setFill()
        context.cgContext.fillEllipse(in: CGRect(x: 65, y: 25, width: 70, height: 70))
    }.pngData()
    let photoRoom = Room(id: fixture.id, createdAt: fixture.createdAt, name: fixture.name,
                             emoji: fixture.emoji, photo: photo, paletteIndex: fixture.paletteIndex)
    HStack {
        RoomAvatar(room: fixture, diameter: 140)
        RoomAvatar(room: photoRoom, diameter: 140)
        RoomAvatar(room: photoRoom, diameter: 30)
    }
}

#endif

#endif
