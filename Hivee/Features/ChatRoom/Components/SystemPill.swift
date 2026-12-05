#if os(iOS)
import SwiftUI

/// A short note from the room itself rather than a person, between the messages: the day and
/// time above each day's first message and after a pause, "New" before the first unread message, "Left the room" at the end.
/// Small secondary text on a slightly see-through capsule the color of the other person's
/// bubbles, so it reads on any room color, belongs with the messages and stays quieter than them.
/// Optionally fades in when it first appears.
struct SystemPill: View {
    let text: Text
    var fadesIn = false
    @State private var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .background(Color(uiColor: .tertiarySystemBackground).opacity(0.75), in: .capsule)
            .opacity(isShown ? 1 : 0)
            .onAppear {
                guard !isShown else { return }
                withAnimation(Motion.gentle(reduceMotion: reduceMotion)) { isShown = true }
            }
    }
}

#endif
