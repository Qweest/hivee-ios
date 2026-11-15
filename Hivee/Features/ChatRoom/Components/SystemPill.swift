#if os(iOS)
import SwiftUI

/// A short note from the room itself rather than a person, between the messages: the date above
/// each day's first message, "New" before the first unread message, "Left the room" at the end.
/// Small secondary text on a slightly see-through capsule the color of the other person's
/// bubbles, so it reads on any room color, belongs with the messages and stays quieter than them.
/// Optionally fades in when it first appears.
struct SystemPill: View {
    let text: String
    var fadesIn = false
    @State private var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String, fadesIn: Bool = false) {
        self.text = text
        self.fadesIn = fadesIn
        _isShown = State(initialValue: !fadesIn)
    }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color(uiColor: .tertiarySystemBackground).opacity(0.75), in: .capsule)
            .opacity(isShown ? 1 : 0)
            .onAppear {
                guard !isShown else { return }
                withAnimation(Motion.gentle(reduceMotion: reduceMotion)) { isShown = true }
            }
    }
}

#if DEBUG
private struct SystemPillPreview: View {
    var body: some View {
        VStack(spacing: 16) {
            SystemPill("New")
            SystemPill("Left the room")
            SystemPill("December 12, 2024")
            SystemPill("New", fadesIn: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Pills") { SystemPillPreview() }
#Preview("Dark") { SystemPillPreview().preferredColorScheme(.dark) }
#Preview("Large text") { SystemPillPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
