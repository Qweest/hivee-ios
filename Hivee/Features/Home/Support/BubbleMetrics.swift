import Foundation
import CoreGraphics

/// Geometry-only constants, shared by rendering and the independent layout tests.
enum BubbleMetrics {
    static let diameter: CGFloat = 140
    static let addDiameter = diameter
    static let stickyAddDiameter: CGFloat = 80
    /// Sized so they read as 34 pt and 26 pt on a bubble shrunk to pinned Add's size.
    static let roomEmojiSize: CGFloat = 34 * diameter / stickyAddDiameter
    static let addSymbolSize: CGFloat = 26 * diameter / stickyAddDiameter
    static let spacing: CGFloat = 6
    static let pitch = diameter + spacing
    static let minimumScale: CGFloat = 0.5
    // Accumulate the shrinkage of inward neighbors; 0 disables compression, 1 fully follows scale.
    static let compressionStrength: CGFloat = 0.85
    static let minimumOpacity: CGFloat = 0.25
    static let fullScaleRadius: CGFloat = 0.35
    /// How far outside the screen bubbles stay rendered, so a neighbor pushed by one layout change
    /// (up to √3 cells, when a room moves next to Add) springs instead of popping in or out.
    static let renderMargin: CGFloat = 200
    static let scrollEdgeAllowance: CGFloat = 24
    static let stickyEdgeGap: CGFloat = 12
    static let stickyCornerRadius: CGFloat = 28
    static let stickyBlendDistance: CGFloat = 48
    static let minimumInteractiveScale: CGFloat = 0.55
    /// The unread badge sits on the rim 30° above the trailing side: in the honeycomb's gap between
    /// the right and upper-right neighbors, so it doesn't reach into either.
    static let badgeAngle: CGFloat = .pi / 6
    /// Where the badge's center sits from the bubble's center, in the bubble's own points.
    static let badgeOffset = CGSize(width: diameter / 2 * cos(badgeAngle), height: -diameter / 2 * sin(badgeAngle))
    /// The delete button while editing: on the rim 30° above the leading side, mirroring the badge.
    static let deleteOffset = CGSize(width: -badgeOffset.width, height: badgeOffset.height)

    /// How far from the screen's middle a point is, as a share of the half-width and half-height:
    /// 1 is the ellipse touching the screen's sides.
    private static func normalizedDistance(_ point: CGPoint, viewport: CGRect) -> CGFloat {
        guard viewport.width > 0, viewport.height > 0 else { return .infinity }
        return hypot((point.x - viewport.midX) / (viewport.width / 2),
                     (point.y - viewport.midY) / (viewport.height / 2))
    }

    /// Where a bubble is drawn, how large and how faded, near the edges of the visible area.
    struct Presentation {
        let point: CGPoint
        let scale: CGFloat
        let opacity: CGFloat
    }

    /// A room bubble's whole presentation, from one distance: what the field works out for every
    /// bubble on every scroll frame.
    static func presentation(at point: CGPoint, viewport: CGRect) -> Presentation {
        let radius = normalizedDistance(point, viewport: viewport)
        let visibility = edgeVisibility(radius: radius)
        return Presentation(point: displayPoint(point, viewport: viewport, radius: radius),
                            scale: minimumScale + (1 - minimumScale) * visibility,
                            opacity: minimumOpacity + (1 - minimumOpacity) * visibility)
    }

    static func scale(at point: CGPoint, viewport: CGRect) -> CGFloat {
        minimumScale + (1 - minimumScale) * edgeVisibility(radius: normalizedDistance(point, viewport: viewport))
    }

    static func opacity(at point: CGPoint, viewport: CGRect) -> CGFloat {
        minimumOpacity + (1 - minimumOpacity) * edgeVisibility(radius: normalizedDistance(point, viewport: viewport))
    }

    static func displayPoint(_ point: CGPoint, viewport: CGRect) -> CGPoint {
        displayPoint(point, viewport: viewport, radius: normalizedDistance(point, viewport: viewport))
    }

    private static func displayPoint(_ point: CGPoint, viewport: CGRect, radius: CGFloat) -> CGPoint {
        guard viewport.width > 0, viewport.height > 0 else { return point }
        let dx = point.x - viewport.midX
        let dy = point.y - viewport.midY
        let distance = hypot(dx, dy)
        guard distance > 0 else { return point }
        // Integrate the scale falloff along the ray from the viewport center.
        // Neighboring radial spacing then follows their scale, rather than applying
        // the same capped offset to every small bubble near the edge.
        let span = 1 - fullScaleRadius
        let t = min(1, max(0, (radius - fullScaleRadius) / span))
        let integratedFalloff = span * (t * t * t - 0.5 * t * t * t * t)
            + max(0, radius - 1)
        let strength = min(1, max(0, compressionStrength))
        let travel = distance / radius * (1 - minimumScale) * integratedFalloff * strength
        return CGPoint(x: point.x - dx / distance * travel,
                       y: point.y - dy / distance * travel)
    }

    /// Add's presentation: like a room's, but pinned inside the visible area's edges and blended
    /// toward its pinned size as it reaches them.
    static func addPresentation(at point: CGPoint, viewport: CGRect, stickyViewport: CGRect? = nil) -> Presentation {
        guard viewport.width > 0, viewport.height > 0 else {
            return Presentation(point: point, scale: 1, opacity: 1)
        }
        let natural = displayPoint(point, viewport: viewport)
        let safeViewport = stickyViewport ?? viewport
        // The pinned control has its own diameter, independent of room size.
        let insetX = min(stickyAddDiameter / 2 + stickyEdgeGap, safeViewport.width / 2)
        let insetY = min(stickyAddDiameter / 2 + stickyEdgeGap, safeViewport.height / 2)
        // The same gap on every side, inside the screen's safe edges.
        let boundary = safeViewport.insetBy(dx: insetX, dy: insetY)
        let radius = min(stickyCornerRadius, min(boundary.width, boundary.height) / 2)
        let core = boundary.insetBy(dx: radius, dy: radius)
        let nearest = CGPoint(x: min(core.maxX, max(core.minX, natural.x)),
                              y: min(core.maxY, max(core.minY, natural.y)))
        let dx = natural.x - nearest.x
        let dy = natural.y - nearest.y
        let distance = hypot(dx, dy)
        let clamped = distance > radius && distance > 0
            ? CGPoint(x: nearest.x + dx / distance * radius, y: nearest.y + dy / distance * radius)
            : natural
        // Signed distance to the rounded boundary: negative inside, positive outside.
        let qx = abs(natural.x - boundary.midX) - (boundary.width / 2 - radius)
        let qy = abs(natural.y - boundary.midY) - (boundary.height / 2 - radius)
        let signedDistance = hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - radius
        let t = min(1, max(0, 1 + signedDistance / stickyBlendDistance))
        let blend = smoothstep(t)
        let normalScale = scale(at: point, viewport: viewport)
        let normalOpacity = opacity(at: point, viewport: viewport)
        return Presentation(point: clamped,
                               scale: normalScale + (stickyAddDiameter / addDiameter - normalScale) * blend,
                               opacity: normalOpacity + (1 - normalOpacity) * blend)
    }

    private static func edgeVisibility(radius: CGFloat) -> CGFloat {
        guard radius.isFinite else { return 0 }
        let t = min(1, max(0, (radius - fullScaleRadius) / (1 - fullScaleRadius)))
        return 1 - smoothstep(t)
    }

    /// Eases a 0…1 value in and out, so a change starts and ends gently.
    private static func smoothstep(_ t: CGFloat) -> CGFloat {
        t * t * (3 - 2 * t)
    }
}
