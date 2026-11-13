#if os(iOS)
import SwiftUI

/// The message field and, once there is something to send, a round send button beside it. On
/// iOS 26 the button's glass morphs out of the field's glass. Sending hands over the text,
/// without surrounding spaces and new lines, and clears the field.
struct MessageComposer: View {
    var send: (String) -> Void = { _ in }
    /// Whether the field is being edited; the room sets it to false to close the keyboard.
    @Binding var isFocused: Bool
    @State private var text = ""
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let minHeight: CGFloat = 44
        static let spacing: CGFloat = 8
        static let textInsets = EdgeInsets(top: 11, leading: 16, bottom: 11, trailing: 16)
        static let maxLines: CGFloat = 5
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
    }

    /// On iOS 26 the glass container morphs the button's glass out of the field's on its own; a
    /// scale on top of it made the button grow from its bottom-trailing corner instead. Removal
    /// still needs a transition, a fade, so the button stays long enough to merge back.
    private var sendTransition: AnyTransition {
        if #available(iOS 26, *) { return .asymmetric(insertion: .identity, removal: .opacity) }
        return reduceMotion ? .opacity : .scale.combined(with: .opacity)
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
            .glassShape(id: "field", in: glass, tint: nil)
    }

    private static let placeholder = "Message"

    private var sendButton: some View {
        Button {
            let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
            text = ""
            send(message)
        } label: {
            Image(systemName: "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: Metrics.minHeight, height: Metrics.minHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassShape(id: "send", in: glass, tint: .accentColor, circular: true)
        .accessibilityLabel("Send")
    }
}

private extension View {
    /// Native glass on iOS 26, identified so the container can morph between shapes; a material
    /// or filled shape on older versions.
    @ViewBuilder
    func glassShape(id: String, in namespace: Namespace.ID, tint: Color?, circular: Bool = false) -> some View {
        let radius: CGFloat = 22 // Half the minimum height: a capsule at one line.
        if #available(iOS 26, *) {
            if circular {
                glassEffect(.regular.tint(tint).interactive(), in: .circle).glassEffectID(id, in: namespace)
            } else {
                glassEffect(.regular.interactive(), in: .rect(cornerRadius: radius)).glassEffectID(id, in: namespace)
            }
        } else if circular {
            background(tint ?? .clear, in: Circle())
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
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
