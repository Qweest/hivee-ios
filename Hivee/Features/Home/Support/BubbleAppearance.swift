#if os(iOS)
import SwiftUI

enum BubbleAppearance {
    /// A room color: a soft tint for the light appearance and a deep shade for the dark one, each
    /// picked by eye rather than derived from a hue, so every color keeps its own warmth and depth.
    struct PaletteColor {
        /// What the edit sheet and VoiceOver call it.
        let name: String
        let light: UInt32
        let dark: UInt32
    }

    /// The room colors, in the order they appear in the edit sheet: warm to cool around the color
    /// wheel, then a neutral. A room keeps its color as a place in this list.
    static let palette: [PaletteColor] = [
        PaletteColor(name: "Coral", light: 0xF5C6B8, dark: 0x5C2F2A),
        PaletteColor(name: "Peach", light: 0xF7D8B5, dark: 0x5E3D22),
        PaletteColor(name: "Sand", light: 0xF0E1AE, dark: 0x504424),
        PaletteColor(name: "Olive", light: 0xDCE0B2, dark: 0x3E4325),
        PaletteColor(name: "Sage", light: 0xCDE0C4, dark: 0x2F4431),
        PaletteColor(name: "Mint", light: 0xBFE5D6, dark: 0x22463A),
        PaletteColor(name: "Teal", light: 0xBDDEE1, dark: 0x1F4247),
        PaletteColor(name: "Sky", light: 0xC5DCF2, dark: 0x22394F),
        PaletteColor(name: "Periwinkle", light: 0xCBD2F4, dark: 0x2B3158),
        PaletteColor(name: "Lavender", light: 0xDCCFF1, dark: 0x3A2C55),
        PaletteColor(name: "Rose", light: 0xF3CBDB, dark: 0x552A3D),
        PaletteColor(name: "Slate", light: 0xD3D9E0, dark: 0x2F353D),
    ]

    /// What the edit sheet and VoiceOver call each palette color.
    static let colorNames = palette.map(\.name)
    static let layoutSpring = Animation.spring(response: 0.48, dampingFraction: 0.78)
    static let insertionSpring = Animation.spring(response: 0.65, dampingFraction: 0.58)
    static let insertionScale: CGFloat = 0.15
    static let reducedMotion = Animation.easeOut(duration: 0.15)
    /// A deleted bubble shrinks in place for this long before the hive closes the gap.
    static let vanishSeconds = 0.35
    static let vanish = Animation.smooth(duration: vanishSeconds)

    static func color(index: Int, dark: Bool) -> Color {
        assert(palette.count == Room.paletteCount, "New rooms pick from Room.paletteCount colors")
        let entry = palette[paletteIndex(index)]
        let rgb = dark ? entry.dark : entry.light
        return Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
                     blue: Double(rgb & 0xFF) / 255)
    }

    /// A room's saved color as a place in the palette; any number lands on one.
    static func paletteIndex(_ index: Int) -> Int {
        ((index % palette.count) + palette.count) % palette.count
    }

    static let addFeedback = SensoryFeedback.impact(flexibility: .soft, intensity: 0.65)
}

#endif
