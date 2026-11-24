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
    /// How long a new bubble waits at Add, so its starting frame is drawn before it springs out.
    static let arrivalCommitDelay: Duration = .milliseconds(20)
    /// The scale a deleted bubble shrinks to, and the one each bubble pops in from in the launch intro.
    static let vanishScale: CGFloat = 0.01
    static let introStartScale: CGFloat = 0.01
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

    /// The room's color as a gentle diagonal gradient within the same color: a touch lighter at the
    /// top leading corner and a touch deeper at the bottom trailing one, the hue sliding a few
    /// degrees between them, so a room reads as one color with some life in it, not a flat fill.
    static func gradient(index: Int, dark: Bool) -> LinearGradient {
        let stops = gradientStops[paletteIndex(index)]
        return LinearGradient(colors: dark ? stops.dark : stops.light,
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Each palette color's two gradient ends, worked out once: the hue slides a few degrees each
    /// way and brightness and saturation shift a little, more in the dark shade, where the same
    /// shift shows less.
    private static let gradientStops: [(light: [Color], dark: [Color])] = palette.map { entry in
        (light: ends(of: entry.light, hueSlide: 0.03, lighten: 0.035, deepen: 0.06),
         dark: ends(of: entry.dark, hueSlide: 0.035, lighten: 0.07, deepen: 0.05))
    }

    private static func ends(of rgb: UInt32, hueSlide: CGFloat, lighten: CGFloat, deepen: CGFloat) -> [Color] {
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        UIColor(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
            .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        func wrap(_ value: CGFloat) -> Double { Double(value - floor(value)) }
        let start = Color(hue: wrap(hue - hueSlide), saturation: Double(saturation * 0.88),
                          brightness: Double(min(1, brightness + lighten)))
        let end = Color(hue: wrap(hue + hueSlide), saturation: Double(min(1, saturation * 1.15 + 0.03)),
                        brightness: Double(max(0, brightness - deepen)))
        return [start, end]
    }

    /// A room's saved color as a place in the palette; any number lands on one.
    static func paletteIndex(_ index: Int) -> Int {
        ((index % palette.count) + palette.count) % palette.count
    }

    static let addFeedback = SensoryFeedback.impact(flexibility: .soft, intensity: 0.65)
    /// A room bubble while a finger is on it: a little smaller and slightly darker.
    static let pressedScale: CGFloat = 0.94
    static let pressedDarkening: Double = 0.12

    /// Room bubbles while Home is being edited. Each bubble draws its own values from these ranges.
    enum Wobble {
        /// How far it tilts each way, in degrees.
        static let degrees: ClosedRange<Double> = 1.6...2.4
        /// One tilt back and forth, in seconds.
        static let period: ClosedRange<Double> = 0.24...0.3
        /// How far its center loops around its place, in points.
        static let drift: ClosedRange<Double> = 0.8...1.4
        /// One loop of the drift, in seconds.
        static let driftPeriod: ClosedRange<Double> = 0.32...0.42
        /// The wobble grows from rest to full over this long when editing starts.
        static let rampIn: TimeInterval = 0.2
        /// How long a bubble or the empty field is held before editing starts.
        static let pressDuration: TimeInterval = 0.5
    }
}

#endif
