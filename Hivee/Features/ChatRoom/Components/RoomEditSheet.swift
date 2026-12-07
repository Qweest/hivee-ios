#if os(iOS)
import SwiftUI

/// The room's name, emoji, background emoji and color, edited live: every change shows at once on the room and on
/// Home, with nothing to save. The name has a section of its own; the emoji and color are under
/// "Appearance", with a picker for the background (emoji, color alone, or overlay), where each picker row opens its picker beneath it, one at a time. The name keeps at least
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
    /// The background picker's own selection, set the moment a segment is chosen. Reading the
    /// room instead would show the old segment until the changed room comes back down from Home,
    /// so the control would snap back and then jump.
    @State private var background: Room.Background
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The row values' sizes at the standard text size, growing with it: the emoji and the color
    /// dot are drawn about the same size, so the Emoji and Color rows look alike.
    @ScaledMetric(relativeTo: .body) private var valueEmoji: CGFloat = Metrics.valueEmoji
    @ScaledMetric(relativeTo: .body) private var valueDot: CGFloat = Metrics.valueDot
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
        _background = State(initialValue: room.background)
    }

    private enum Metrics {
        /// The name row's height at the standard text size; the field fills it, so the whole row
        /// takes taps. It grows with larger text.
        static let nameRow: CGFloat = 48
        static let valueEmoji: CGFloat = 32
        static let valueDot: CGFloat = 28
        /// How far each value reaches above and below the row's text at the standard text size.
        /// The values give that much back, so at the standard size the rows keep their text's
        /// height; at larger sizes they still grow with the values, which never reach the rows
        /// next to them.
        static let emojiOverhang = overhang(UIFont.systemFont(ofSize: valueEmoji).lineHeight)
        static let dotOverhang = overhang(valueDot)

        private static func overhang(_ height: CGFloat) -> CGFloat {
            let body = UIFont.preferredFont(forTextStyle: .body,
                                            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
            return max(0, (height - body.lineHeight) / 2)
        }
        static let dotOutline: CGFloat = 0.35
        static let dotGap: CGFloat = 8
        static let swatch: CGFloat = 36
        static let swatchSpacing: CGFloat = 6
        static let swatchLineSpacing: CGFloat = 10
        static let ring: CGFloat = 3
        static let ringGap: CGFloat = 3
        /// The colors' side margin, matching the rows' own.
        static let rowMargin: CGFloat = 20
        static let colorsPadding: CGFloat = 8
        /// How many colors a line holds, most first: all of them in one line where there is room,
        /// otherwise lines of equal length.
        static let colorsPerLine = [12, 6, 4, 3]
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
                        backgroundRow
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
        .onChange(of: background) { _, chosen in
            if chosen != room.background { update(room.edited(background: chosen)) }
        }
        .onChange(of: room.background) { _, saved in background = saved }
    }

    /// "Emoji" with the room's emoji; tapping shows or hides every emoji beneath it.
    private var emojiRow: some View {
        pickerRow(.emoji, title: "Emoji", value: room.emoji, hint: "emoji") {
            Text(room.emoji)
                .font(.system(size: valueEmoji))
                .fixedSize()
                .padding(.vertical, -Metrics.emojiOverhang)
        }
        .accessibilityIdentifier("room-emoji-row")
    }

    /// "Background" with a segmented picker: the emoji over the color, the color alone, or the
    /// emoji under the solid overlay. The picker sits beside the title where the row has room,
    /// otherwise under it, as in Settings.
    private var backgroundRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Metrics.dotGap) {
                Text("Background")
                Spacer()
                backgroundPicker.fixedSize()
            }
            VStack(alignment: .leading, spacing: Metrics.dotGap) {
                Text("Background")
                backgroundPicker
            }
        }
        // The title is the picker's label for VoiceOver, so it is read once.
        .accessibilityElement(children: .contain)
    }

    private var backgroundPicker: some View {
        Picker("Background", selection: $background) {
            ForEach(Room.Background.allCases, id: \.self) { background in
                Text(Self.title(of: background)).tag(background)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("room-background-picker")
    }

    private static func title(of background: Room.Background) -> String {
        switch background {
        case .emoji: "Emoji"
        case .color: "Color"
        case .overlay: "Overlay"
        }
    }

    /// A row that shows or hides its picker beneath it, the way Calendar's date rows open a
    /// calendar. Opening one closes the other and ends any typing, so one thing is open at a time.
    private func pickerRow(_ picker: Panel, title: String, value: String, hint: String,
                           @ViewBuilder content: () -> some View) -> some View {
        let isOpen = open == picker
        return Button {
            if !isOpen { endTyping() }
            withAnimation(Motion.spring(reduceMotion: reduceMotion)) { open = isOpen ? nil : picker }
        } label: {
            // At accessibility text sizes the value goes under the title, as in Settings, rather
            // than squeezing both onto one line and breaking their words.
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Metrics.dotGap) {
                        Text(title)
                        HStack(spacing: Metrics.dotGap) { content() }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: Metrics.dotGap) {
                        Text(title)
                        Spacer()
                        content()
                    }
                }
            }
            .foregroundStyle(.primary)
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
        let index = colorIndex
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
            .fill(BubbleAppearance.gradient(index: index, dark: colorScheme == .dark))
            .overlay { Circle().strokeBorder(Color.primary.opacity(Metrics.dotOutline), lineWidth: 1) }
            .frame(width: valueDot, height: valueDot)
            .padding(.vertical, -Metrics.dotOverhang)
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
        let indices = Array(BubbleAppearance.palette.indices)
        let lines = stride(from: 0, to: indices.count, by: perLine).map { Array(indices[$0..<min($0 + perLine, indices.count)]) }
        return Grid(horizontalSpacing: Metrics.swatchSpacing, verticalSpacing: Metrics.swatchLineSpacing) {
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
        let isSelected = colorIndex == index
        return Button {
            update(room.edited(paletteIndex: index))
        } label: {
            Circle()
                .fill(BubbleAppearance.gradient(index: index, dark: colorScheme == .dark))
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

    /// The room's color as a place in the palette.
    private var colorIndex: Int { BubbleAppearance.paletteIndex(room.paletteIndex) }

    /// Closes the keyboard: the name field is a UIKit field, outside SwiftUI's focus.
    private func endTyping() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func closePicker() {
        guard open != nil else { return }
        withAnimation(Motion.spring(reduceMotion: reduceMotion)) { open = nil }
    }
}

#if DEBUG
/// The sheet over its room, open from the start; Edit Room opens it again after closing.
struct RoomEditSheetGallery: View {
    @State private var room: Room
    @State private var isEditing = true

    init(name: String? = nil) {
        let fixture = Room.fixtures(count: 1)[0]
        _room = State(initialValue: name.map { fixture.edited(name: $0) } ?? fixture)
    }

    var body: some View {
        RoomBackground(room: room)
            .overlay { Button("Edit Room") { isEditing = true }.buttonStyle(.glass) }
            .sheet(isPresented: $isEditing) {
                RoomEditSheet(room: room) { room = $0 }
            }
    }
}

#Preview("Edit room") { RoomEditSheetGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { RoomEditSheetGallery(name: "Holographic White House on the Lake") }
#endif

#endif
