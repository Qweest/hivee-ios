#if os(iOS)
import SwiftUI
import UIKit

/// The system text view, for the composer's field. SwiftUI's text field has no inner content
/// inset, so its own scrolling is clipped inside any padding; the text view's container inset
/// keeps the padding inside the scrolling area, so text scrolls to the field's edge, and it
/// hides selection handles whose text has scrolled out. It grows with its text up to
/// `maxLines` lines, then scrolls.
struct ComposerTextView: UIViewRepresentable {
    @Binding var text: String
    /// Whether the field is being edited; set it to false to close the keyboard.
    @Binding var isFocused: Bool
    let placeholder: String
    let insets: EdgeInsets
    let minHeight: CGFloat
    let maxLines: CGFloat
    /// Read so a text size change re-measures the field, not only its font.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeUIView(context: Context) -> FieldTextView {
        let view = FieldTextView()
        view.accessibilityIdentifier = "composer-field"
        view.delegate = context.coordinator
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = .label
        view.backgroundColor = .clear
        view.textContainer.lineFragmentPadding = 0
        view.textContainerInset = UIEdgeInsets(top: insets.top, left: insets.leading,
                                               bottom: insets.bottom, right: insets.trailing)
        view.showsVerticalScrollIndicator = false
        view.isScrollEnabled = false
        view.accessibilityLabel = placeholder
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: FieldTextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text {
            view.text = text
            // Setting the text first delivers keystrokes still on their way, such as typing that
            // carries on right after Send clears the field. They land inside this view update,
            // where their change to the binding is lost, which left typed text under the
            // placeholder with no send button. Keep them, with the caret after them, and hand
            // them to the binding once the update is over.
            if view.text != text {
                view.selectedRange = NSRange(location: (view.text as NSString).length, length: 0)
                let coordinator = context.coordinator
                DispatchQueue.main.async { coordinator.parent.text = view.text }
            }
        }
        if !isFocused && view.isFirstResponder {
            // Outside the view update, where UIKit can end editing safely.
            DispatchQueue.main.async { view.resignFirstResponder() }
        }
        if context.coordinator.dynamicTypeSize != dynamicTypeSize {
            context.coordinator.dynamicTypeSize = dynamicTypeSize
            view.invalidateIntrinsicContentSize()
        }
    }

    /// The text's height with its insets, from one line up to `maxLines`; beyond that the view
    /// keeps that height and scrolls. Only measures: whether it scrolls is decided by the view from
    /// the size it is actually given.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView view: FieldTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        let fitting = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let lineHeight = view.font?.lineHeight ?? UIFont.preferredFont(forTextStyle: .body).lineHeight
        let maxHeight = (lineHeight * maxLines + insets.top + insets.bottom).rounded(.up)
        return CGSize(width: width, height: min(max(fitting, minHeight), maxHeight))
    }

    /// Scrolls only when its text is taller than the height it was given. Decided at layout, from
    /// its real size: SwiftUI also measures the field at other widths (unlimited, or the ideal
    /// width of the bar it sits in), where one long word fits on a line or two. Switching
    /// scrolling off for those and back on reset the scroll position, so the end of a long word
    /// never stayed in view.
    final class FieldTextView: UITextView {
        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.width > 0 else { return }
            let fitting = sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude)).height
            let scrolls = fitting > bounds.height + 1
            guard isScrollEnabled != scrolls else { return }
            isScrollEnabled = scrolls
            // Once it starts scrolling, keep the line being typed in view.
            if scrolls { DispatchQueue.main.async { self.scrollRangeToVisible(self.selectedRange) } }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ComposerTextView
        var dynamicTypeSize: DynamicTypeSize?

        init(parent: ComposerTextView) { self.parent = parent }

        func textViewDidChange(_ view: UITextView) {
            parent.text = view.text
        }

        func textViewDidBeginEditing(_ view: UITextView) {
            if !parent.isFocused { parent.isFocused = true }
        }

        /// Also called when the keyboard is dragged away or the room closes it.
        func textViewDidEndEditing(_ view: UITextView) {
            if parent.isFocused { parent.isFocused = false }
        }
    }
}
#endif
