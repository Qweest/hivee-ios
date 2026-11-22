import CoreGraphics

/// How wide the room's contents get on wide screens: the iPhone Duo opened, iPad and iPhone in
/// landscape. It is wider than any iPhone in portrait, so phones use their full width, and it is
/// the same for bubbles and the footer's controls, so the message field is as wide as the widest
/// message.
enum ReadableWidth {
    static let max: CGFloat = 520
}
