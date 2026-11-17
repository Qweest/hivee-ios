#if os(iOS)
import SwiftUI

/// The room's name, emoji and color, edited live: every change shows at once on the room and on
/// Home, with nothing to save. The name has a section of its own; the emoji and color are under
/// "Appearance", where the color row opens a row of the room colors beneath it. The name keeps at least one character: while the field is empty or only
/// spaces, the room goes back to the name it had when the sheet opened, which the empty field
/// shows as its placeholder.
struct RoomEditSheet: View {
    let room: Room
    let update: (Room) -> Void
    @State private var name: String
    /// The name when the sheet opened: the room's name whenever the field holds none. State, so
    /// it is set once: the sheet is rebuilt with the renamed room after every change.
    @State private var openingName: String
    @State private var emoji: String
    /// The emoji when the sheet opened: the room's emoji whenever the field holds none.
    @State private var openingEmoji: String
    /// The row of colors under the Color row is showing.
    @State private var showsColors = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    init(room: Room, update: @escaping (Room) -> Void) {
        self.room = room
        self.update = update
        _name = State(initialValue: room.name)
        _openingName = State(initialValue: room.name)
        _emoji = State(initialValue: room.emoji)
        _openingEmoji = State(initialValue: room.emoji)
    }

    private enum Metrics {
        /// The name row's height at the standard text size; the field fills it, so the whole row
        /// takes taps. It grows with larger text.
        static let nameRow: CGFloat = 48
        static let dot: CGFloat = 16
        static let dotOutline: CGFloat = 0.35
        static let dotGap: CGFloat = 8
        static let swatch: CGFloat = 44
        static let swatchSpacing: CGFloat = 12
        static let ring: CGFloat = 3
        static let ringGap: CGFloat = 3
        /// The colors' side margin, matching the rows' own.
        static let rowMargin: CGFloat = 20
        static let colorsPadding: CGFloat = 8
        /// How many colors a line holds, most first: all of them in one line where there is room,
        /// otherwise lines of equal length.
        static let colorsPerLine = [8, 4, 2]
    }

    private static let colorsID = "room-colors"

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    Section("Name") {
                        // The field takes the whole row, so a tap anywhere in it starts editing.
                        // Emptied, it shows the name the room keeps.
                        RowField(text: $name, label: nil, placeholder: openingName,
                                 kind: .text(limit: Room.maxNameLength), began: closeColors)
                            .frame(maxWidth: .infinity, minHeight: Metrics.nameRow)
                            .listRowInsets(EdgeInsets())
                            .accessibilityLabel("Name")
                            .accessibilityIdentifier("room-name-field")
                    }
                    Section("Appearance") {
                        // Tapping opens the emoji keyboard; the emoji picked replaces the room's.
                        RowField(text: $emoji, label: "Emoji", placeholder: openingEmoji, kind: .emoji,
                                 began: closeColors)
                            .frame(maxWidth: .infinity, minHeight: Metrics.nameRow)
                            .listRowInsets(EdgeInsets())
                            .accessibilityLabel("Emoji")
                            .accessibilityIdentifier("room-emoji-field")
                        colorRow
                        if showsColors {
                            colors.id(Self.colorsID)
                        }
                    }
                }
                // Opened, the colors scroll fully into view, so the sheet keeps its height and the
                // form moves instead. Run once the row exists, on the same spring that opens it.
                .onChange(of: showsColors) { _, shows in
                    guard shows else { return }
                    withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                        proxy.scrollTo(Self.colorsID, anchor: .bottom)
                    }
                }
            }
            .navigationTitle("Edit Room")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        // Half height, and nearly full when pulled up; the form scrolls if it is taller.
        .presentationDetents([.medium, .large])
        // Every change renames the room; an empty name brings back the one it had on opening.
        .onChange(of: name) { _, text in
            let next = Room.validName(text) ?? openingName
            if next != room.name { update(room.edited(name: next)) }
        }
        // Likewise, an emptied emoji brings back the one it had on opening.
        .onChange(of: emoji) { _, text in
            let next = Room.validEmoji(text) ?? openingEmoji
            if next != room.emoji { update(room.edited(emoji: next)) }
        }
    }


    /// "Color" with the room's color as a dot and its name; tapping shows or hides the row of
    /// colors beneath it, the way Calendar's date rows open a calendar. The value is tinted while
    /// the colors show. Opening it ends any typing, so one thing is open at a time.
    private var colorRow: some View {
        let index = room.paletteIndex % BubbleAppearance.hues.count
        return Button {
            if !showsColors {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) { showsColors.toggle() }
        } label: {
            HStack(spacing: Metrics.dotGap) {
                Text("Color")
                    .foregroundStyle(.primary)
                Spacer()
                dot(index)
                Text(BubbleAppearance.colorNames[index])
                    .foregroundStyle(showsColors ? Color.accentColor : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Color")
        .accessibilityValue(BubbleAppearance.colorNames[index])
        .accessibilityHint(showsColors ? "Hides the colors" : "Shows the colors")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("room-color-row")
    }

    /// The room's color as a small circle, with a faint outline so it shows on the sheet's glass,
    /// which takes on the room's own color.
    private func dot(_ index: Int) -> some View {
        Circle()
            .fill(BubbleAppearance.color(index: index, dark: colorScheme == .dark))
            .overlay { Circle().strokeBorder(Color.primary.opacity(Metrics.dotOutline), lineWidth: 1) }
            .frame(width: Metrics.dot, height: Metrics.dot)
    }

    /// The room colors as a grid of circles spread across the row, the way Reminders shows list
    /// colors: one line where all fit, otherwise even lines. The room's color is ringed. Tapping one
    /// applies it at once, and the grid stays open.
    private var colors: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Metrics.colorsPerLine, id: \.self) { perLine in
                colorGrid(perLine: perLine)
            }
        }
        .padding(.horizontal, Metrics.rowMargin)
        .padding(.vertical, Metrics.colorsPadding)
        .listRowInsets(EdgeInsets())
    }

    private func colorGrid(perLine: Int) -> some View {
        let indices = Array(BubbleAppearance.hues.indices)
        let lines = stride(from: 0, to: indices.count, by: perLine).map { Array(indices[$0..<min($0 + perLine, indices.count)]) }
        return Grid(horizontalSpacing: Metrics.swatchSpacing, verticalSpacing: Metrics.swatchSpacing) {
            ForEach(lines, id: \.self) { line in
                GridRow {
                    ForEach(line, id: \.self) { index in
                        swatch(index).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func swatch(_ index: Int) -> some View {
        let isSelected = room.paletteIndex % BubbleAppearance.hues.count == index
        return Button {
            update(room.edited(paletteIndex: index))
        } label: {
            Circle()
                .fill(BubbleAppearance.color(index: index, dark: colorScheme == .dark))
                // The same faint outline as the dot: the sheet takes on the room's color, so the
                // room's own circle would otherwise vanish into it.
                .overlay { Circle().strokeBorder(Color.primary.opacity(Metrics.dotOutline), lineWidth: 1) }
                .frame(width: Metrics.swatch, height: Metrics.swatch)
                .padding(Metrics.ringGap + Metrics.ring)
                .overlay {
                    Circle().strokeBorder(isSelected ? Color.primary : .clear, lineWidth: Metrics.ring)
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(BubbleAppearance.colorNames[index])
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func closeColors() {
        guard showsColors else { return }
        withAnimation(Motion.spring(reduceMotion: reduceMotion)) { showsColors = false }
    }

    private var paletteIndex: Binding<Int> {
        Binding {
            room.paletteIndex % BubbleAppearance.hues.count
        } set: { index in
            update(room.edited(paletteIndex: index))
        }
    }
}

/// A form row that is one system text field: its title on the left and the value on the right,
/// so a tap anywhere in the row starts editing. Changes are checked before they are made, so
/// refused text never shows:
/// - `.text(limit:)` refuses typing or pasting past the limit (a paste keeps what fits). SwiftUI's
///   text field has no limit of its own, and trimming its text afterwards briefly drew the extra
///   letters, or, once the text was at the limit, did not reach the field at all. Text still being
///   composed (as with a Japanese keyboard) is let through and trimmed once committed.
/// - `.emoji` opens on the emoji keyboard, takes only emoji, keeps one: the emoji typed replaces
///   the one there and editing ends. Deleting empties it.
private struct RowField: UIViewRepresentable {
    enum Kind: Equatable {
        case text(limit: Int)
        case emoji
    }

    @Binding var text: String
    /// Shown at the start of the row, with the value then aligned right; without one, the text
    /// starts where the row's content would.
    let label: String?
    let placeholder: String
    let kind: Kind
    /// Editing started.
    var began: () -> Void = {}

    func makeUIView(context: Context) -> UITextField {
        let field: RowTextField = kind == .emoji ? EmojiRowTextField() : RowTextField()
        if let label {
            let title = UILabel()
            title.text = label
            title.font = .preferredFont(forTextStyle: .body)
            title.adjustsFontForContentSizeCategory = true
            title.textColor = .label
            title.isAccessibilityElement = false
            field.leftView = title
            field.leftViewMode = .always
            field.textAlignment = .right
        }
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.returnKeyType = .done
        field.clearButtonMode = kind == .emoji ? .never : .whileEditing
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
            switch parent.kind {
            case .emoji:
                // Deleting empties it, wherever the (hidden) cursor is; an emoji replaces what is
                // there; anything else is refused.
                if string.isEmpty {
                    field.text = ""
                    changed(field)
                    return false
                }
                guard let emoji = Room.validEmoji(string) else { return false }
                field.text = emoji
                changed(field)
                field.resignFirstResponder()
                return false
            case .text(let limit):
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
        }

        @objc func changed(_ field: UITextField) {
            var text = field.text ?? ""
            if case .text(let limit) = parent.kind, field.markedTextRange == nil, text.count > limit {
                text = String(text.prefix(limit))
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

/// A text field filling its form row, with the row's title as its left view: the title and text
/// sit where a form row's own content would, and taps anywhere in the row land on the field.
private class RowTextField: UITextField {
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
        let start = leftView == nil ? Self.insets.left : leftViewRect(forBounds: bounds).maxX + Self.titleGap
        rect.size.width -= start - rect.minX
        rect.origin.x = start
        return rect
    }
}

/// A row field that asks for the emoji keyboard. iOS has no emoji-only keyboard type; naming the
/// emoji input mode as the field's preferred one opens it when it is enabled, and otherwise the
/// usual keyboard, where the globe key reaches it. No caret: the field only ever holds one emoji.
private final class EmojiRowTextField: RowTextField {
    override var textInputContextIdentifier: String? { "" }

    override var textInputMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" } ?? super.textInputMode
    }

    override func caretRect(for position: UITextPosition) -> CGRect { .zero }

    /// Backspace clears the emoji wherever the hidden cursor is; with the cursor before the emoji
    /// there would otherwise be nothing to delete.
    override func deleteBackward() {
        guard hasText else { return }
        text = ""
        sendActions(for: .editingChanged)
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
