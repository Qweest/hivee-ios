#if os(iOS)
import SwiftUI

/// Every emoji in a grid that scrolls sideways, the way the emoji keyboard shows them: grouped by
/// category, each group headed by its name, with a bar of category symbols underneath. Tapping a
/// symbol jumps to its category, and the bar follows the scrolling. The selected emoji is ringed;
/// tapping another picks it.
struct EmojiPicker: View {
    let selected: String
    let pick: (String) -> Void
    @State private var scroll = ScrollPosition()
    /// The category at the start of the visible grid.
    @State private var current = EmojiCatalog.categories[0].id
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let rows = 5
        static let cell: CGFloat = 40
        /// Emoji keep their size at every text size, like the room's emoji elsewhere: larger ones
        /// would leave room for too few.
        static let glyph: CGFloat = 30
        static let spacing: CGFloat = 4
        static let categorySpacing: CGFloat = 16
        static let ring: CGFloat = 2
        /// The side margin, matching the form rows' own.
        static let margin: CGFloat = 20
        static let barHeight: CGFloat = 36
        /// Columns shown before the room's emoji when the picker opens.
        static let leadIn = 2
        static var column: CGFloat { cell + spacing }
    }

    private static let categories = EmojiCatalog.categories

    /// Where each category starts along the grid. Every cell has the same size, so this is known
    /// without laying anything out: the grid only builds the cells on screen, so an emoji further
    /// along cannot be scrolled to by name.
    private static let starts: [CGFloat] = {
        var x: CGFloat = 0
        return categories.map { category in
            defer {
                let columns = (category.entries.count + Metrics.rows - 1) / Metrics.rows
                x += CGFloat(columns) * Metrics.column - Metrics.spacing + Metrics.categorySpacing
            }
            return x
        }
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The current category's name stays put while its emoji scroll, as on the keyboard.
            Text(Self.categories.first { $0.id == current }?.name ?? "")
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
            LazyHStack(alignment: .top, spacing: Metrics.categorySpacing) {
                ForEach(Self.categories) { category in
                    section(category)
                }
            }
            .padding(.vertical, Metrics.spacing * 2)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scroll)
        .contentMargins(.horizontal, Metrics.margin, for: .scrollContent)
        // The bar follows the category at the grid's leading edge.
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.x + geometry.contentInsets.leading
        } action: { _, leading in
            let index = Self.starts.lastIndex { $0 <= leading + Metrics.column / 2 } ?? 0
            let id = Self.categories[index].id
            if id != current { current = id }
        }
    }

    /// Opens with the room's emoji in view, a couple of columns in from the leading edge.
    private func showSelected() {
        guard let index = Self.categories.firstIndex(where: { $0.entries.contains { $0.emoji == selected } }),
              let position = Self.categories[index].entries.firstIndex(where: { $0.emoji == selected }) else { return }
        let column = position / Metrics.rows
        current = Self.categories[index].id
        scrollTo(Self.starts[index] + CGFloat(max(0, column - Metrics.leadIn)) * Metrics.column)
    }

    /// Puts a point of the grid at its leading margin.
    private func scrollTo(_ x: CGFloat) {
        scroll.scrollTo(x: x)
    }

    private func section(_ category: EmojiCatalog.Category) -> some View {
        LazyHGrid(rows: Array(repeating: GridItem(.fixed(Metrics.cell), spacing: Metrics.spacing), count: Metrics.rows),
                  spacing: Metrics.spacing) {
            ForEach(category.entries, id: \.emoji) { entry in
                cell(entry)
            }
        }
    }

    private func cell(_ entry: EmojiCatalog.Entry) -> some View {
        let isSelected = entry.emoji == selected
        return Button {
            pick(entry.emoji)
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

    /// One symbol per category, spread across the row; the current one in the accent color.
    private var categoryBar: some View {
        HStack(spacing: 0) {
            ForEach(Self.categories) { category in
                let isCurrent = category.id == current
                Button {
                    let index = Self.categories.firstIndex { $0.id == category.id } ?? 0
                    withAnimation(Motion.spring(reduceMotion: reduceMotion)) { scrollTo(Self.starts[index]) }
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
