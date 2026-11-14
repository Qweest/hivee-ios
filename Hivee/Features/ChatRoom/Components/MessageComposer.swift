#if os(iOS)
import SwiftUI

/// The message field and, once there is something to send, a round send button beside it, its
/// glass morphing out of the field's glass. Sending hands over the text,
/// without surrounding spaces and new lines, and clears the field.
struct MessageComposer: View {
    var send: (String) -> Void = { _ in }
    /// Where the field is on screen and how it looks, so a sent message can start from it.
    var fieldChanged: (ComposerField) -> Void = { _ in }
    /// Whether the field is being edited; the room sets it to false to close the keyboard.
    @Binding var isFocused: Bool
    @State private var text = ""
    /// Counts sends; each one drops the composer behind the keyboard and springs it back up.
    @State private var sends = 0
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let minHeight: CGFloat = 44
        static let spacing: CGFloat = 8
        static let textInsets = EdgeInsets(top: 11, leading: 16, bottom: 11, trailing: 16)
        /// Half the minimum height: a capsule at one line.
        static let cornerRadius: CGFloat = 22
        static let maxLines: CGFloat = 5
        /// How far past its own height the composer drops on send, to clear the bar's bottom padding.
        nonisolated static let dropMargin: CGFloat = 16
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GlassGroup(spacing: Metrics.spacing) {
            HStack(alignment: .bottom, spacing: Metrics.spacing) {
                field
                if canSend {
                    sendButton
                        .transition(sendTransition)
                }
            }
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: canSend)
        // On send the composer, already empty and one line high, jumps down out of view behind the
        // keyboard and springs back up, as if the field became the message and a fresh one slid in.
        // Only the drawing moves; with Reduce Motion it stays put.
        .keyframeAnimator(initialValue: CGFloat.zero, trigger: sends) { content, drop in
            content.visualEffect { effect, proxy in
                effect.offset(y: drop * (proxy.size.height + Metrics.dropMargin))
            }
        } keyframes: { _ in
            MoveKeyframe(reduceMotion ? 0 : 1)
            SpringKeyframe(0, spring: Motion.springCurve)
        }
    }

    /// The glass container morphs the button's glass out of the field's on its own; a scale on
    /// top of it made the button grow from its bottom-trailing corner instead. Removal still needs
    /// a transition, a fade, so the button stays long enough to merge back.
    private var sendTransition: AnyTransition {
        .asymmetric(insertion: .identity, removal: .opacity)
    }

    /// The system text view with its insets inside its scrolling area, so long text scrolls to
    /// the glass edge; the placeholder sits where the first line starts.
    private var field: some View {
        ComposerTextView(text: $text, isFocused: $isFocused, placeholder: Self.placeholder, insets: Metrics.textInsets,
                         minHeight: Metrics.minHeight, maxLines: Metrics.maxLines)
            .overlay(alignment: .topLeading) {
                // Hides with the first character, without joining the send button's spring.
                Text(Self.placeholder)
                    .foregroundStyle(Color(uiColor: .placeholderText))
                    .padding(Metrics.textInsets)
                    .opacity(text.isEmpty ? 1 : 0)
                    .animation(nil, value: text.isEmpty)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .glassShape(id: "field", in: glass, tint: nil, radius: Metrics.cornerRadius)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                fieldChanged(ComposerField(frame: frame, cornerRadius: Metrics.cornerRadius, textInsets: Metrics.textInsets))
            }
    }

    private static let placeholder = "Message"

    private var sendButton: some View {
        Button {
            let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
            // The button stays tappable while it fades out after a send; a second tap then finds
            // the field empty and must not send an empty message.
            guard !message.isEmpty else { return }
            send(message)
            // Empty and back to one line at once, out of sight while it slides back up.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { text = "" }
            sends += 1
        } label: {
            Image(systemName: "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: Metrics.minHeight, height: Metrics.minHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassShape(id: "send", in: glass, tint: .accentColor, radius: Metrics.minHeight / 2, circular: true)
        .accessibilityLabel("Send")
    }
}

private extension View {
    /// Native glass, identified so the container can morph between shapes.
    @ViewBuilder
    func glassShape(id: String, in namespace: Namespace.ID, tint: Color?, radius: CGFloat, circular: Bool = false) -> some View {
        if circular {
            glassEffect(.regular.tint(tint).interactive(), in: .circle).glassEffectID(id, in: namespace)
        } else {
            glassEffect(.regular.interactive(), in: .rect(cornerRadius: radius)).glassEffectID(id, in: namespace)
        }
    }
}

/// The composer's field as a sent message starts from it: where it is on screen, its corner
/// radius and where its text sits inside it. Reported by the composer from its own metrics, so a
/// change to the field's look carries over to the message.
struct ComposerField: Equatable {
    var frame: CGRect
    var cornerRadius: CGFloat
    var textInsets: EdgeInsets
}

#if DEBUG
private struct ComposerPreview: View {
    @State private var isFocused = false

    var body: some View {
        VStack {
            Spacer()
            MessageComposer(isFocused: $isFocused).padding(.horizontal, 12).padding(.bottom, 8)
        }
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Composer") { ComposerPreview() }
#Preview("Dark") { ComposerPreview().preferredColorScheme(.dark) }
#Preview("Large text") { ComposerPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
