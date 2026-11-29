#if os(iOS)
import SwiftUI
import UIKit

/// A form row that is one system text field, so a tap anywhere in the row starts editing. Typing
/// or pasting past the limit is refused before it shows (a paste keeps what fits): SwiftUI's text
/// field has no limit of its own, and trimming its text afterwards briefly drew the extra letters,
/// or, once the text was at the limit, did not reach the field at all. Text still being composed
/// (as with a Japanese keyboard) is let through and trimmed once committed.
struct RowField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let limit: Int
    /// Editing started.
    var began: () -> Void = {}

    func makeUIView(context: Context) -> UITextField {
        let field = RowTextField()
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.placeholder = placeholder
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: RowField

        init(parent: RowField) { self.parent = parent }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            let limit = parent.limit
            guard field.markedTextRange == nil, let current = field.text,
                  let swiftRange = Range(range, in: current) else { return true }
            let next = current.replacingCharacters(in: swiftRange, with: string)
            if next.count <= limit { return true }
            // Too long: a paste keeps what fits; a typed letter is simply refused.
            let room = limit - (current.count - current[swiftRange].count)
            guard room > 0, let target = field.textRange(for: range) else { return false }
            field.replace(target, withText: String(string.prefix(room)))
            changed(field)
            return false
        }

        @objc func changed(_ field: UITextField) {
            var text = field.text ?? ""
            if field.markedTextRange == nil, text.count > parent.limit {
                text = String(text.prefix(parent.limit))
                field.text = text
            }
            parent.text = text
        }

        func textFieldDidBeginEditing(_ field: UITextField) {
            parent.began()
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }
    }
}

/// A text field filling its form row: the text sits where a form row's own content would, and
/// taps anywhere in the row land on the field.
private final class RowTextField: UITextField {
    /// The row's own margins, moved inside the field. The placeholder is not inset separately:
    /// UIKit places it from `textRect`, so insetting it too pushed it a second margin to the right.
    private static let insets = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)

    override func textRect(forBounds bounds: CGRect) -> CGRect { super.textRect(forBounds: bounds.inset(by: Self.insets)) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { super.editingRect(forBounds: bounds.inset(by: Self.insets)) }
    override func clearButtonRect(forBounds bounds: CGRect) -> CGRect { super.clearButtonRect(forBounds: bounds.inset(by: Self.insets)) }
}

private extension UITextField {
    func textRange(for range: NSRange) -> UITextRange? {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length) else { return nil }
        return textRange(from: start, to: end)
    }
}

#if DEBUG
struct RowFieldGallery: View {
    @State private var name = "Misty Speakeasy"
    @State private var long = "Holographic White House on the Lake"
    @State private var empty = ""

    var body: some View {
        Form {
            Section("Name") { field($name) }
            Section("Long name") { field($long) }
            Section("Empty") { field($empty) }
        }
    }

    private func field(_ text: Binding<String>) -> some View {
        RowField(text: text, placeholder: "Misty Speakeasy", limit: 40)
            .frame(maxWidth: .infinity, minHeight: 48)
            .listRowInsets(EdgeInsets())
    }
}

#Preview("Names") { RowFieldGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { RowFieldGallery() }
#endif

#endif
