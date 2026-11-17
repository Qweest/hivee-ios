#if os(iOS)
import SwiftUI

/// The room's name, emoji and color, edited live: every change shows at once on the room and on
/// Home, with nothing to save. The name has a section of its own; the emoji and color are under
/// "Appearance", where each row opens its picker beneath it, one at a time. The name keeps at least
/// one character: while the field is empty or only spaces, the room goes back to the name it had
/// when the sheet opened, which the empty field shows as its placeholder.
struct RoomEditSheet: View {
    let room: Room
    let update: (Room) -> Void
    @State private var name: String
    /// The name when the sheet opened: the room's name whenever the field holds none. State, so
    /// it is set once: the sheet is rebuilt with the renamed room after every change.
    @State private var openingName: String
    /// The picker showing under its row, if any.
    @State private var open: Panel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    /// The row values' sizes at the standard text size, growing with it: the emoji and the color
    /// dot are drawn about the same size, so the Emoji and Color rows look alike.
    @ScaledMetric(relativeTo: .body) private var valueEmoji: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var valueDot: CGFloat = 28
    @Environment(\.colorScheme) private var colorScheme

    private enum Panel: String {
        case emoji = "room-emoji-picker"
        case colors = "room-colors"
    }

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

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    Section("Name") {
                        // The field takes the whole row, so a tap anywhere in it starts editing.
                        // Emptied, it shows the name the room keeps.
                        RowField(text: $name, placeholder: openingName, limit: Room.maxNameLength,
                                 began: closePicker)
                            .frame(maxWidth: .infinity, minHeight: Metrics.nameRow)
                            .listRowInsets(EdgeInsets())
                            .accessibilityLabel("Name")
                            .accessibilityIdentifier("room-name-field")
                    }
                    Section("Appearance") {
                        emojiRow
                        if open == .emoji {
                            EmojiPicker(selected: room.emoji) { emoji in
                                if emoji != room.emoji { update(room.edited(emoji: emoji)) }
                            }
                            .listRowInsets(EdgeInsets())
                            .id(Panel.emoji.rawValue)
                        }
                        colorRow
                        if open == .colors {
                            colors.id(Panel.colors.rawValue)
                        }
                    }
                }
                // An opened picker scrolls fully into view, so the sheet keeps its height and the
                // form moves instead. Run once the row exists, on the same spring that opens it.
                .onChange(of: open) { _, picker in
                    guard let picker else { return }
                    withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                        proxy.scrollTo(picker.rawValue, anchor: .bottom)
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
    }

    /// "Emoji" with the room's emoji; tapping shows or hides every emoji beneath it.
    private var emojiRow: some View {
        pickerRow(.emoji, title: "Emoji", value: room.emoji, hint: "emoji") {
            Text(room.emoji)
                .font(.system(size: valueEmoji))
                .fixedSize()
                .rowValueHeight()
        }
        .accessibilityIdentifier("room-emoji-row")
    }

    /// A row that shows or hides its picker beneath it, the way Calendar's date rows open a
    /// calendar. Opening one closes the other and ends any typing, so one thing is open at a time.
    private func pickerRow(_ picker: Panel, title: String, value: String, hint: String,
                           @ViewBuilder content: () -> some View) -> some View {
        let isOpen = open == picker
        return Button {
            if !isOpen {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) { open = isOpen ? nil : picker }
        } label: {
            HStack(spacing: Metrics.dotGap) {
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
                content()
            }
            .contentShape(.rect)
        }
        // The default style in a form: the row highlights while pressed, as in Settings. It tints
        // the label with the accent color, so the title is set back to the primary color.
        .tint(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(isOpen ? "Hides the \(hint)" : "Shows the \(hint)")
        .accessibilityAddTraits(.isButton)
    }

    /// "Color" with the room's color as a dot and its name, which is tinted while the colors show.
    private var colorRow: some View {
        let index = room.paletteIndex % BubbleAppearance.hues.count
        return pickerRow(.colors, title: "Color", value: BubbleAppearance.colorNames[index], hint: "colors") {
            dot(index)
            Text(BubbleAppearance.colorNames[index])
                .foregroundStyle(open == .colors ? Color.accentColor : .secondary)
        }
        .accessibilityIdentifier("room-color-row")
    }

    /// The room's color as a small circle, with a faint outline so it shows on the sheet's glass,
    /// which takes on the room's own color.
    private func dot(_ index: Int) -> some View {
        Circle()
            .fill(BubbleAppearance.color(index: index, dark: colorScheme == .dark))
            .overlay { Circle().strokeBorder(Color.primary.opacity(Metrics.dotOutline), lineWidth: 1) }
            .frame(width: valueDot, height: valueDot)
            .rowValueHeight()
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

    private func closePicker() {
        guard open != nil else { return }
        withAnimation(Motion.spring(reduceMotion: reduceMotion)) { open = nil }
    }
}

/// A form row that is one system text field, so a tap anywhere in the row starts editing. Typing
/// or pasting past the limit is refused before it shows (a paste keeps what fits): SwiftUI's text
/// field has no limit of its own, and trimming its text afterwards briefly drew the extra letters,
/// or, once the text was at the limit, did not reach the field at all. Text still being composed
/// (as with a Japanese keyboard) is let through and trimmed once committed.
private struct RowField: UIViewRepresentable {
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
    /// The row's own margins, moved inside the field.
    private static let insets = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)

    override func textRect(forBounds bounds: CGRect) -> CGRect { super.textRect(forBounds: bounds.inset(by: Self.insets)) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { super.editingRect(forBounds: bounds.inset(by: Self.insets)) }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { super.placeholderRect(forBounds: bounds.inset(by: Self.insets)) }
    override func clearButtonRect(forBounds bounds: CGRect) -> CGRect { super.clearButtonRect(forBounds: bounds.inset(by: Self.insets)) }
}

private extension View {
    /// Takes no height in the row, so a value drawn larger than the row's text (the emoji, the color
    /// dot) does not make the row taller; it is still as wide as it is drawn.
    func rowValueHeight() -> some View {
        frame(height: 0)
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
