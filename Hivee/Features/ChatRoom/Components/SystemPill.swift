#if os(iOS)
import SwiftUI

/// A short note from the room itself rather than a person, between the messages: the day and
/// time above each day's first message and after a pause, "New" before the first unread message, "Left the room" at the end.
/// Small secondary text on a see-through capsule of the solid overlay's color (white in light
/// mode, black in dark mode): it shows as a soft patch on the room's color and melts into the
/// overlay, leaving just the text, so it always stays quieter than the messages.
/// Optionally fades in when it first appears.
struct SystemPill: View {
    let text: Text
    var fadesIn = false
    @State private var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    /// The capsule's opacity: black in dark mode, white in light mode.
    private static let darkFill = 0.3
    private static let lightFill = 0.75

    init(_ text: String, fadesIn: Bool = false) {
        self.init(Text(text), fadesIn: fadesIn)
    }

    init(_ text: Text, fadesIn: Bool = false) {
        self.text = text
        self.fadesIn = fadesIn
        _isShown = State(initialValue: !fadesIn)
    }

    var body: some View {
        text
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(fill, in: .capsule)
            .opacity(isShown ? 1 : 0)
            .onAppear {
                guard !isShown else { return }
                withAnimation(Motion.gentle(reduceMotion: reduceMotion)) { isShown = true }
            }
    }

    private var fill: Color {
        colorScheme == .dark ? .black.opacity(Self.darkFill) : .white.opacity(Self.lightFill)
    }
}

#endif
