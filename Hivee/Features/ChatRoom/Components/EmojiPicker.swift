#if os(iOS)
import SwiftUI

/// Every emoji in a grid that scrolls sideways, the way the emoji keyboard shows them, sorted into
/// categories: the current category's name above the grid, and a bar of category symbols beneath
/// it. Tapping a symbol jumps to its category, and the name and bar follow the scrolling. The
/// selected emoji is ringed; tapping another picks it.
struct EmojiPicker: View {
    let selected: String
    let pick: (String) -> Void
    @State private var scroll = ScrollPosition()
    /// The category at the start of the visible grid, as an index into `categories`.
    @State private var current = 0
    /// The category a tap on the bar is sliding to: the bar shows it at once and ignores the
    /// categories scrolled past on the way, or one the grid cannot bring all the way to the edge.
    @State private var jump: Int?
    /// The latest `pick`, for the cells: they are compared by the selected emoji alone, so they
    /// keep the action they were built with, which holds the room as it was then.
    @State private var action = PickAction()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    fileprivate enum Metrics {
        static let cell: CGFloat = 40
        /// Emoji keep their size at every text size, like the room's emoji elsewhere: larger ones
        /// would leave room for too few.
        static let glyph: CGFloat = 30
        static let spacing: CGFloat = 4
        static let ring: CGFloat = 2
        /// The side margin, matching the form rows' own.
        static let margin: CGFloat = 20
        static let barHeight: CGFloat = 36
        /// Columns shown before the room's emoji when the picker opens.
        static let leadIn = 2
        static var column: CGFloat { cell + spacing }
    }

    private static let categories = EmojiCatalog.categories
    private static let layout = EmojiCatalog.pickerGrid

    var body: some View {
        let _ = action.update(pick)
        VStack(alignment: .leading, spacing: 0) {
            // The current category's name stays put while its emoji scroll, as on the keyboard.
            Text(Self.categories[current].name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, Metrics.margin)
                .padding(.top, Metrics.spacing * 3)
            grid
            categoryBar
        }
        .onAppear(perform: showSelected)
    }

    private var grid: some View {
        ScrollView(.horizontal) {
            // Its own view, compared by the selected emoji alone, so a new current category redraws
            // only the name and the bar, not the grid.
            EmojiCells(selected: selected, action: action)
                .equatable()
                .padding(.vertical, Metrics.spacing * 2)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scroll)
        .contentMargins(.horizontal, Metrics.margin, for: .scrollContent)
        // The bar follows the category at the grid's leading edge, or the last one once the grid
        // is scrolled to its end. Reduced to the category, so the action runs only when it changes.
        .onScrollGeometryChange(for: Int.self) { geometry in
            let end = geometry.contentSize.width + geometry.contentInsets.trailing - geometry.containerSize.width
            if geometry.contentOffset.x >= end - 1 { return Self.categories.count - 1 }
            let leading = geometry.contentOffset.x + geometry.contentInsets.leading
            return Self.layout.category(atColumn: Int((leading / Metrics.column).rounded()))
        } action: { _, category in
            if jump == nil, category != current { current = category }
        }
        // A jump ends when the grid comes to rest, or when the user takes over.
        .onScrollPhaseChange { _, phase in
            if phase == .idle || phase == .interacting { jump = nil }
        }
    }

    /// Opens with the room's emoji in view, a couple of columns in from the leading edge.
    private func showSelected() {
        guard let column = Self.layout.column(of: selected) else { return }
        current = Self.layout.category(atColumn: column)
        scroll.scrollTo(x: CGFloat(max(Self.layout.startColumns[current], column - Metrics.leadIn)) * Metrics.column)
    }

    /// One symbol per category, spread across the row; the current one in the accent color.
    private var categoryBar: some View {
        HStack(spacing: 0) {
            ForEach(Self.categories.indices, id: \.self) { index in
                let category = Self.categories[index]
                let isCurrent = index == current
                Button {
                    current = index
                    jump = index
                    withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                        scroll.scrollTo(x: CGFloat(Self.layout.startColumns[index]) * Metrics.column)
                    }
                } label: {
                    Image(systemName: category.symbol)
                        .font(.body)
                        .foregroundStyle(isCurrent ? Color.accentColor : .secondary)
                        .frame(maxWidth: .infinity, minHeight: Metrics.barHeight)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(category.name)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .padding(.horizontal, Metrics.margin / 2)
        .padding(.bottom, Metrics.spacing * 2)
    }
}

/// The grid's cells: every emoji, in columns of five, with the empty places that end each
/// category. Lazy, so only the columns on screen are built.
private struct EmojiCells: View, Equatable {
    let selected: String
    let action: PickAction
    private typealias Metrics = EmojiPicker.Metrics
    private static let layout = EmojiCatalog.pickerGrid

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.selected == rhs.selected }

    var body: some View {
        LazyHGrid(rows: Array(repeating: GridItem(.fixed(Metrics.cell), spacing: Metrics.spacing), count: Self.layout.rows),
                  spacing: Metrics.spacing) {
            ForEach(Self.layout.slots.indices, id: \.self) { index in
                if let entry = Self.layout.slots[index] {
                    cell(entry)
                } else {
                    Color.clear.frame(width: Metrics.cell, height: Metrics.cell)
                }
            }
        }
    }

    private func cell(_ entry: EmojiCatalog.Entry) -> some View {
        let isSelected = entry.emoji == selected
        return Button {
            action.pick(entry.emoji)
        } label: {
            Text(entry.emoji)
                .font(.system(size: Metrics.glyph))
                .frame(width: Metrics.cell, height: Metrics.cell)
                .overlay {
                    if isSelected {
                        Circle().strokeBorder(Color.primary, lineWidth: Metrics.ring)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(entry.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Holds the picker's current `pick` for cells that are not rebuilt with it.
private final class PickAction {
    private(set) var pick: (String) -> Void = { _ in }
    func update(_ pick: @escaping (String) -> Void) { self.pick = pick }
}

#if DEBUG
private struct EmojiPickerPreview: View {
    @State var selected: String
    var body: some View {
        Form {
            Section {
                EmojiPicker(selected: selected) { selected = $0 }
                    .listRowInsets(EdgeInsets())
            }
        }
    }
}

#Preview("Emoji picker") { EmojiPickerPreview(selected: "🦊") }
#Preview("Dark") { EmojiPickerPreview(selected: "😀").preferredColorScheme(.dark) }
#Preview("Large text") {
    EmojiPickerPreview(selected: "🚲").environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
