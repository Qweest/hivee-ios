import Foundation
import CoreGraphics

/// Geometry-only constants, shared by rendering and the independent layout tests.
enum BubbleMetrics {
    static let diameter: CGFloat = 140
    static let roomEmojiSize: CGFloat = 59.5
    static let addDiameter = diameter
    static let stickyAddDiameter: CGFloat = 80
    static let addSymbolSize: CGFloat = 26 * 1.75
    static let spacing: CGFloat = 6
    static let pitch = diameter + spacing
    static let minimumScale: CGFloat = 0.5
    // Accumulate the shrinkage of inward neighbors; 0 disables compression, 1 fully follows scale.
    static let compressionStrength: CGFloat = 0.85
    static let minimumOpacity: CGFloat = 0.25
    static let fullScaleRadius: CGFloat = 0.35
    static let renderMargin: CGFloat = pitch * 2
    static let scrollEdgeAllowance: CGFloat = 24
    static let stickyBottomExtra: CGFloat = 24
    static let stickyEdgeGap: CGFloat = 12
    static let stickyCornerRadius: CGFloat = 28
    static let stickyBlendDistance: CGFloat = 48
    static let minimumInteractiveScale: CGFloat = 0.55

    static func normalizedDistance(_ point: CGPoint, viewport: CGRect) -> CGFloat {
        guard viewport.width > 0, viewport.height > 0 else { return .infinity }
        return hypot((point.x - viewport.midX) / (viewport.width / 2),
                     (point.y - viewport.midY) / (viewport.height / 2))
    }

    static func scale(at point: CGPoint, viewport: CGRect) -> CGFloat {
        minimumScale + (1 - minimumScale) * edgeVisibility(at: point, viewport: viewport)
    }

    static func opacity(at point: CGPoint, viewport: CGRect) -> CGFloat {
        minimumOpacity + (1 - minimumOpacity) * edgeVisibility(at: point, viewport: viewport)
    }

    static func displayPoint(_ point: CGPoint, viewport: CGRect) -> CGPoint {
        guard viewport.width > 0, viewport.height > 0 else { return point }
        let dx = point.x - viewport.midX
        let dy = point.y - viewport.midY
        let distance = hypot(dx, dy)
        guard distance > 0 else { return point }
        // Integrate the scale falloff along the ray from the viewport center.
        // Neighboring radial spacing then follows their scale, rather than applying
        // the same capped offset to every small bubble near the edge.
        let radius = normalizedDistance(point, viewport: viewport)
        let span = 1 - fullScaleRadius
        let t = min(1, max(0, (radius - fullScaleRadius) / span))
        let integratedFalloff = span * (t * t * t - 0.5 * t * t * t * t)
            + max(0, radius - 1)
        let strength = min(1, max(0, compressionStrength))
        let travel = distance / radius * (1 - minimumScale) * integratedFalloff * strength
        return CGPoint(x: point.x - dx / distance * travel,
                       y: point.y - dy / distance * travel)
    }

    struct AddPresentation {
        let point: CGPoint
        let scale: CGFloat
        let opacity: CGFloat
    }

    static func addPresentation(at point: CGPoint, viewport: CGRect, stickyViewport: CGRect? = nil) -> AddPresentation {
        guard viewport.width > 0, viewport.height > 0 else {
            return AddPresentation(point: point, scale: 1, opacity: 1)
        }
        let natural = displayPoint(point, viewport: viewport)
        let safeViewport = stickyViewport ?? viewport
        // The pinned control has its own diameter, independent of room size.
        let insetX = min(stickyAddDiameter / 2 + stickyEdgeGap, safeViewport.width / 2)
        let insetY = min(stickyAddDiameter / 2 + stickyEdgeGap, safeViewport.height / 2)
        var boundary = safeViewport.insetBy(dx: insetX, dy: insetY)
        boundary.size.height -= min(stickyBottomExtra, boundary.height)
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
        return AddPresentation(point: clamped,
                               scale: normalScale + (stickyAddDiameter / addDiameter - normalScale) * blend,
                               opacity: normalOpacity + (1 - normalOpacity) * blend)
    }

    private static func edgeVisibility(at point: CGPoint, viewport: CGRect) -> CGFloat {
        let distance = normalizedDistance(point, viewport: viewport)
        guard distance.isFinite else { return 0 }
        let t = min(1, max(0, (distance - fullScaleRadius) / (1 - fullScaleRadius)))
        return 1 - smoothstep(t)
    }

    /// Eases a 0…1 value in and out, so a change starts and ends gently.
    private static func smoothstep(_ t: CGFloat) -> CGFloat {
        t * t * (3 - 2 * t)
    }
}
