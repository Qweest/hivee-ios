#if os(iOS)
import SwiftUI
import UIKit

struct MessageBubble: View {
    let message: ChatMessage
    let maximumWidth: CGFloat
    var isInFlight = false

    private var outgoing: Bool { message.sender == .local }

    var body: some View {
        MessageBubbleSurface(message: message)
            .opacity(isInFlight ? 0 : 1)
            .background {
                if isInFlight {
                    GeometryReader { geometry in
                        Color.clear.anchorPreference(key: MessageSendTarget.self, value: .bounds) { anchor in
                            [message.id: MessageSendDestination(bounds: anchor, layoutSize: geometry.size)]
                        }
                    }
                }
            }
            .allowsHitTesting(!isInFlight)
            .accessibilityHidden(isInFlight)
            .contentShape(.interaction, RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contextMenu {
                Button {
                    UIPasteboard.general.string = message.text
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
            }
            .accessibilityLabel("\(outgoing ? "You" : "Partner"): \(message.text)")
            .frame(maxWidth: maximumWidth, alignment: outgoing ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: outgoing ? .trailing : .leading)
    }
}

struct MessageBubbleSurface: View {
    let message: ChatMessage
    var fillsFrame = false
    private var outgoing: Bool { message.sender == .local }

    var body: some View {
        Text(message.text)
            .font(.body)
            .foregroundStyle(outgoing ? Color.white : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: fillsFrame ? .infinity : nil, maxHeight: fillsFrame ? .infinity : nil,
                   alignment: .topLeading)
            .background(outgoing ? Color.blue : Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

#endif
