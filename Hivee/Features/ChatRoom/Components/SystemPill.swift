#if os(iOS)
import SwiftUI

/// A short note from the room itself rather than a person, in secondary text on a mostly opaque
/// capsule the color of the other person's bubbles, so it reads on any room color, belongs with the
/// messages and stays lighter than them: "New" before the first unread message in the conversation, and the empty-room
/// footer's line. The compact size is for markers between messages, like "New", so they stay
/// quieter than the messages; the regular size is for a sentence such as the footer's. Optionally
/// fades in when it first appears.
struct SystemPill: View {
    let text: String
    var isCompact = false
    var fadesIn = false
    @State private var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ text: String, compact: Bool = false, fadesIn: Bool = false) {
        self.text = text
        self.isCompact = compact
        self.fadesIn = fadesIn
        _isShown = State(initialValue: !fadesIn)
    }

    var body: some View {
        Text(text)
            .font(isCompact ? .footnote : .subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, isCompact ? 10 : 14)
            .padding(.vertical, isCompact ? 4 : 8)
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
            SystemPill("New", compact: true)
            SystemPill("No one else is in this room")
            SystemPill("New", compact: true, fadesIn: true)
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
