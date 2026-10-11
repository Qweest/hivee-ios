#if os(iOS)
import SwiftUI
import UIKit

/// Native editing with padding inside the scrollable text container.
struct MessageTextInput: UIViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeUIView(context: Context) -> DraftTextView {
        let view = DraftTextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = .label
        view.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        view.textContainer.lineFragmentPadding = 0
        view.alwaysBounceVertical = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.accessibilityLabel = "Message"
        view.accessibilityIdentifier = "chat-message-input"
        return view
    }

    func updateUIView(_ view: DraftTextView, context: Context) {
        context.coordinator.text = $text
        // Avoid replacing native editing state, selection, or marked text on keystrokes.
        if view.text != text {
            view.text = text
            if text.isEmpty { view.setContentOffset(.zero, animated: false) }
            view.invalidateIntrinsicContentSize()
        }
        view.setNeedsLayout()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: DraftTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let lineHeight = uiView.font?.lineHeight ?? 20
        let padding = uiView.textContainerInset.top + uiView.textContainerInset.bottom
        let measured = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: min(max(measured, lineHeight + padding), lineHeight * 5 + padding))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
            textView.invalidateIntrinsicContentSize()
            textView.setNeedsLayout()
        }
    }
}

final class DraftTextView: UITextView {
    private let placeholder = UILabel()

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        placeholder.text = "Message"
        placeholder.textColor = .placeholderText
        placeholder.isUserInteractionEnabled = false
        placeholder.isAccessibilityElement = false
        addSubview(placeholder)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        placeholder.font = font
        placeholder.isHidden = !text.isEmpty
        placeholder.frame = CGRect(x: textContainerInset.left, y: textContainerInset.top,
                                   width: max(0, bounds.width - textContainerInset.left - textContainerInset.right),
                                   height: font?.lineHeight ?? 20)
    }
}

#endif
