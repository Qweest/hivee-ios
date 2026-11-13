#if os(iOS)
import SwiftUI

/// The message field and, once there is something to send, a round send button beside it. On
/// iOS 26 the button's glass morphs out of the field's glass. Nothing is sent yet: sending only
/// clears the field.
struct MessageComposer: View {
    @State private var text = ""
    /// The height of the text with its insets; the field grows to it, up to five lines.
    @State private var contentHeight = Metrics.minHeight
    @FocusState private var isFocused: Bool
    @Namespace private var glass
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let minHeight: CGFloat = 44
        static let spacing: CGFloat = 8
        static let textInsets = EdgeInsets(top: 11, leading: 16, bottom: 11, trailing: 16)
        static let maxLines: CGFloat = 5
    }

    private var maxHeight: CGFloat {
        lineHeight * Metrics.maxLines + Metrics.textInsets.top + Metrics.textInsets.bottom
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
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }
            }
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: canSend)
    }

    /// A native scroll view fills the glass shape edge to edge and holds the field with its
    /// insets, so long text scrolls right up to the shape's edge instead of being cut at an
    /// inner line. SwiftUI's field has no inner content inset of its own: padding around it
    /// would leave its scrolling clipped inside the padding. It grows with the text up to five
    /// lines, then scrolls, following new text at the end.
    private var field: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                TextField("Message", text: $text, axis: .vertical)
                    .focused($isFocused)
                    .padding(Metrics.textInsets)
                    .frame(maxWidth: .infinity, minHeight: Metrics.minHeight, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    .id(Self.contentID)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(contentHeight, maxHeight))
            .onChange(of: text) { proxy.scrollTo(Self.contentID, anchor: .bottom) }
        }
        // The insets are part of the field: tapping them focuses it too.
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .glassShape(id: "field", in: glass, tint: nil)
    }

    private static let contentID = "composer-text"

    private var sendButton: some View {
        Button {
            text = ""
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
    var body: some View {
        VStack {
            Spacer()
            MessageComposer().padding(.horizontal, 12).padding(.bottom, 8)
        }
        .background(BubbleAppearance.color(index: 4, dark: false).ignoresSafeArea())
    }
}

#Preview("Composer") { ComposerPreview() }
#Preview("Dark") { ComposerPreview().preferredColorScheme(.dark) }
#Preview("Large text") { ComposerPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
