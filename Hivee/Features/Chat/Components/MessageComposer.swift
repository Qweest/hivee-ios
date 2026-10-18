#if os(iOS)
import SwiftUI

struct MessageComposer: View {
    @ObservedObject var conversation: Conversation
    @ObservedObject private var draft: MessageDraft
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var composerGlass
    @ScaledMetric(relativeTo: .body) private var sendDiameter = 44.0
    @State private var inputFrame: CGRect = .zero
    @State private var showsSendControl = false
    private let onSend: (CGRect) -> Void

    init(conversation: Conversation, onSend: @escaping (CGRect) -> Void) {
        self.conversation = conversation
        self.draft = conversation.composer
        self.onSend = onSend
    }

    var body: some View {
        composerSurface
            .onChange(of: draft.canSend, initial: true) { _, canSend in
                withAnimation(reduceMotion ? nil : MessageSendAnimation.composer) {
                    showsSendControl = canSend
                }
            }
            .alert("Message not sent", isPresented: Binding(get: { conversation.sendError != nil },
                                                           set: { if !$0 { conversation.sendError = nil } })) {
                Button("OK", role: .cancel) { conversation.sendError = nil }
            } message: { Text(conversation.sendError ?? "") }
    }

    @ViewBuilder
    private var composerSurface: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 8) {
                controls
            }
        } else {
            controls
        }
    }

    private var controls: some View {
        HStack(alignment: .bottom, spacing: 10) {
            inputSurface
                .background {
                    GeometryReader { geometry in
                        let frame = geometry.frame(in: .named(MessageSendAnimation.coordinateSpace))
                        Color.clear
                            .onAppear { inputFrame = frame }
                            .onChange(of: frame) { _, newFrame in inputFrame = newFrame }
                    }
                }
            if showsSendControl {
                sendControl
                    .transition(reduceMotion ? .opacity : .scale(scale: 0).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var input: some View {
        MessageTextInput(text: $draft.text)
    }

    @ViewBuilder
    private var inputSurface: some View {
        if #available(iOS 26, *) {
            input
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
                .glassEffectID("message-input", in: composerGlass)
        } else {
            input.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
    }

    private var sendButton: some View {
        Button {
            onSend(inputFrame)
        } label: {
            Image(systemName: "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: sendDiameter, height: sendDiameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!draft.canSend || conversation.isSending)
        .accessibilityLabel("Send message")
        .accessibilityIdentifier("chat-send-message")
    }

    @ViewBuilder
    private var sendControl: some View {
        if #available(iOS 26, *) {
            sendButton
                .glassEffect(.regular.tint(.blue).interactive(), in: .circle)
                .glassEffectID("send-message", in: composerGlass)
                .glassEffectTransition(reduceMotion ? .identity : .materialize)
        } else {
            sendButton
                .background(Color.blue, in: Circle())
        }
    }
}

#endif
