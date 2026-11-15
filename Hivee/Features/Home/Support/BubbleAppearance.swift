#if os(iOS)
import SwiftUI

enum BubbleAppearance {
    static let hues: [Double] = [0.08, 0.15, 0.29, 0.43, 0.54, 0.65, 0.78, 0.93]
    /// What VoiceOver calls each palette color.
    static let colorNames = ["Orange", "Yellow", "Green", "Mint", "Cyan", "Blue", "Purple", "Pink"]
    static let layoutSpring = Animation.spring(response: 0.48, dampingFraction: 0.78)
    static let insertionSpring = Animation.spring(response: 0.65, dampingFraction: 0.58)
    static let insertionScale: CGFloat = 0.15
    static let reducedMotion = Animation.easeOut(duration: 0.15)
    /// A deleted bubble shrinks in place for this long before the hive closes the gap.
    static let vanishSeconds = 0.35
    static let vanish = Animation.smooth(duration: vanishSeconds)

    static func color(index: Int, dark: Bool) -> Color {
        Color(hue: hues[index % hues.count], saturation: dark ? 0.32 : 0.22, brightness: dark ? 0.42 : 0.94)
    }

    static let addFeedback = SensoryFeedback.impact(flexibility: .soft, intensity: 0.65)
}

#endif
