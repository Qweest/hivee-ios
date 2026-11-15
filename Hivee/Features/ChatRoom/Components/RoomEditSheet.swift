#if os(iOS)
import SwiftUI

/// The room's name and color, edited live: every change shows at once on the room and on Home,
/// with nothing to save. The name keeps at least one character: while the field is empty or only
/// spaces, the room goes back to the name it had when the sheet opened, which the empty field
/// shows as its placeholder.
struct RoomEditSheet: View {
    let room: Room
    let update: (Room) -> Void
    @State private var name: String
    /// The name when the sheet opened: the room's name whenever the field holds none. State, so
    /// it is set once: the sheet is rebuilt with the renamed room after every change.
    @State private var openingName: String
    /// The form's full height, header included, so the sheet is exactly as tall as its rows.
    @State private var height: CGFloat = Metrics.startHeight
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    init(room: Room, update: @escaping (Room) -> Void) {
        self.room = room
        self.update = update
        _name = State(initialValue: room.name)
        _openingName = State(initialValue: room.name)
    }

    private enum Metrics {
        /// The name row's height at the standard text size; the field fills it, so the whole row
        /// takes taps. It grows with larger text.
        static let nameRow: CGFloat = 48
        static let dot: CGFloat = 16
        static let dotOutline: CGFloat = 0.35
        static let dotGap: CGFloat = 6
        /// Until the form is measured.
        static let startHeight: CGFloat = 240
        /// Space kept below the last row.
        static let bottomMargin: CGFloat = 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // "Name" and the field in one row, the field taking the whole row so a tap
                    // anywhere in it starts editing. Emptied, it shows the name the room keeps.
                    LimitedTextField(text: $name, label: "Name", placeholder: openingName, limit: Room.maxNameLength)
                        .frame(maxWidth: .infinity, minHeight: Metrics.nameRow)
                        .listRowInsets(EdgeInsets())
                        .accessibilityLabel("Name")
                        .accessibilityIdentifier("room-name-field")
                    colors
                }
            }
            // The sheet fits the form; the keyboard's space is not counted, so it does not grow
            // when typing.
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentSize.height + geometry.contentInsets.top + Metrics.bottomMargin
            } action: { _, measured in
                if abs(measured - height) > 0.5 { height = measured }
            }
            .navigationTitle("Edit Room")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.height(height)])
        // Every change renames the room; an empty name brings back the one it had on opening.
        .onChange(of: name) { _, text in
            let next = Room.validName(text) ?? openingName
            if next != room.name { update(room.edited(name: next)) }
        }
    }


    /// "Color" with the current color's name; tapping opens the system menu of the room colors,
    /// each with its dot, the current one checked.
    private var colors: some View {
        Picker("Color", selection: paletteIndex) {
            ForEach(BubbleAppearance.hues.indices, id: \.self) { index in
                Label {
                    Text(BubbleAppearance.colorNames[index])
                } icon: {
                    Image(uiImage: Self.dot(BubbleAppearance.color(index: index, dark: colorScheme == .dark),
                                            dark: colorScheme == .dark))
                }
                .tag(index)
            }
        }
        .pickerStyle(.menu)
    }

    /// A filled circle in its own color: menus draw symbols and template images in one color, so
    /// each dot is an image that keeps its color. A faint outline keeps it visible on the sheet's
    /// glass, which takes on the room's own color.
    private static func dot(_ color: Color, dark: Bool) -> UIImage {
        // The picker sets the dot right against the color's name in the row, so the image carries
        // the gap after it.
        let size = CGSize(width: Metrics.dot + Metrics.dotGap, height: Metrics.dot)
        return UIGraphicsImageRenderer(size: size).image { _ in
            let circle = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: Metrics.dot, height: Metrics.dot).insetBy(dx: 0.5, dy: 0.5))
            UIColor(color).setFill()
            circle.fill()
            UIColor(white: dark ? 1 : 0, alpha: Metrics.dotOutline).setStroke()
            circle.lineWidth = 1
            circle.stroke()
        }.withRenderingMode(.alwaysOriginal)
    }

    private var paletteIndex: Binding<Int> {
        Binding {
            room.paletteIndex % BubbleAppearance.hues.count
        } set: { index in
            update(room.edited(paletteIndex: index))
        }
    }
}

/// A system text field that refuses typing or pasting past `limit` characters before the change
/// is made, so the extra text never shows. SwiftUI's text field has no limit of its own, and
/// trimming its text afterwards briefly drew the extra letters, or, once the text was already at
/// the limit, did not reach the field at all. Text still being composed (as with a Japanese
/// keyboard) is let through and trimmed once it is committed.
private struct LimitedTextField: UIViewRepresentable {
    @Binding var text: String
    /// Shown at the start of the row, before the right-aligned text.
    let label: String
    let placeholder: String
    let limit: Int

    func makeUIView(context: Context) -> UITextField {
        let field = RowTextField()
        let title = UILabel()
        title.text = label
        title.font = .preferredFont(forTextStyle: .body)
        title.adjustsFontForContentSizeCategory = true
        title.textColor = .label
        title.isAccessibilityElement = false
        field.leftView = title
        field.leftViewMode = .always
        field.textAlignment = .right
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
        var parent: LimitedTextField

        init(parent: LimitedTextField) { self.parent = parent }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            guard field.markedTextRange == nil, let current = field.text,
                  let swiftRange = Range(range, in: current) else { return true }
            let next = current.replacingCharacters(in: swiftRange, with: string)
            if next.count <= parent.limit { return true }
            // Too long: a paste keeps what fits; a typed letter is simply refused.
            let room = parent.limit - (current.count - current[swiftRange].count)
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

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }
    }
}

/// A text field filling its form row, with the row's title as its left view: the title and text
/// sit where a form row's own content would, and taps anywhere in the row land on the field.
private final class RowTextField: UITextField {
    /// The row's own margins, moved inside the field; and the gap between the title and the text.
    private static let insets = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
    private static let titleGap: CGFloat = 12

    private var content: (CGRect) -> CGRect { { $0.inset(by: Self.insets) } }

    override func leftViewRect(forBounds bounds: CGRect) -> CGRect {
        let size = leftView?.intrinsicContentSize ?? .zero
        return CGRect(x: Self.insets.left, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
    }

    override func textRect(forBounds bounds: CGRect) -> CGRect { text(in: bounds) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { text(in: bounds) }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { text(in: bounds) }

    override func clearButtonRect(forBounds bounds: CGRect) -> CGRect {
        super.clearButtonRect(forBounds: content(bounds))
    }

    /// After the title, up to the clear button while editing.
    private func text(in bounds: CGRect) -> CGRect {
        var rect = super.textRect(forBounds: content(bounds))
        let start = leftViewRect(forBounds: bounds).maxX + Self.titleGap
        rect.size.width -= start - rect.minX
        rect.origin.x = start
        return rect
    }
}

private extension UITextField {
    func textRange(for range: NSRange) -> UITextRange? {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length) else { return nil }
        return textRange(from: start, to: end)
    }
}

#if DEBUG
private struct RoomEditSheetPreview: View {
    @State private var room: Room
    init(name: String? = nil) {
        let fixture = Room.fixtures(count: 1)[0]
        _room = State(initialValue: name.map { fixture.edited(name: $0) } ?? fixture)
    }

    var body: some View {
        RoomBackground(room: room)
            .sheet(isPresented: .constant(true)) {
                RoomEditSheet(room: room) { room = $0 }
            }
    }
}

#Preview("Edit room") { RoomEditSheetPreview() }
#Preview("Dark") { RoomEditSheetPreview().preferredColorScheme(.dark) }
#Preview("Long name / large text") {
    RoomEditSheetPreview(name: "Holographic White House on the Lake")
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
