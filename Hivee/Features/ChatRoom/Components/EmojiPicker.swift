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
    /// The category a tap on the bar is sliding to: the bar shows it at once and ignores the
    /// categories scrolled past on the way, or one the grid cannot bring all the way to the edge.
    @State private var jump: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let rows = 5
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

    /// One place in the grid: an emoji, or an empty cell that ends a category's last column or
    /// leaves a blank column between categories.
    private struct Slot: Identifiable {
        let id: Int
        let entry: EmojiCatalog.Entry?
    }

    private static let categories = EmojiCatalog.categories

    /// Every category in one grid of identical columns: each filled out to whole columns, then a
    /// blank column. The grid only builds the columns on screen and estimates the rest from them;
    /// with every column alike the estimate is exact, so a computed offset always lands where it
    /// should. (Separate grids per category in a lazy stack were estimated from whichever ones
    /// were built, so jumps landed short, long, or moved back as more were built.)
    private static let layout: (slots: [Slot], startColumns: [Int]) = {
        var slots: [Slot] = []
        var starts: [Int] = []
        for category in categories {
            starts.append(slots.count / Metrics.rows)
            for entry in category.entries { slots.append(Slot(id: slots.count, entry: entry)) }
            let filled = (slots.count + Metrics.rows - 1) / Metrics.rows * Metrics.rows + Metrics.rows
            while slots.count < filled { slots.append(Slot(id: slots.count, entry: nil)) }
        }
        return (slots, starts)
    }()

    private static func start(of index: Int) -> CGFloat {
        CGFloat(layout.startColumns[index]) * Metrics.column
    }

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
            LazyHGrid(rows: Array(repeating: GridItem(.fixed(Metrics.cell), spacing: Metrics.spacing), count: Metrics.rows),
                      spacing: Metrics.spacing) {
                ForEach(Self.layout.slots) { slot in
                    if let entry = slot.entry {
                        cell(entry)
                    } else {
                        Color.clear.frame(width: Metrics.cell, height: Metrics.cell)
                    }
                }
            }
            .padding(.vertical, Metrics.spacing * 2)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($scroll)
        .contentMargins(.horizontal, Metrics.margin, for: .scrollContent)
        // The bar follows the category at the grid's leading edge, or the last one once the grid
        // is scrolled to its end.
        .onScrollGeometryChange(for: Edge.self) { geometry in
            let leading = geometry.contentOffset.x + geometry.contentInsets.leading
            let end = geometry.contentSize.width + geometry.contentInsets.trailing - geometry.containerSize.width
            return Edge(leading: leading, atEnd: geometry.contentOffset.x >= end - 1)
        } action: { _, edge in
            guard jump == nil else { return }
            let index = edge.atEnd ? Self.categories.count - 1
                : Self.categories.indices.last { Self.start(of: $0) <= edge.leading + Metrics.column / 2 } ?? 0
            let id = Self.categories[index].id
            if id != current { current = id }
        }
        // A jump ends when the grid comes to rest, or when the user takes over.
        .onScrollPhaseChange { _, phase in
            if phase == .idle || phase == .interacting { jump = nil }
        }
    }

    private struct Edge: Equatable {
        let leading: CGFloat
        let atEnd: Bool
    }

    /// Opens with the room's emoji in view, a couple of columns in from the leading edge.
    private func showSelected() {
        guard let index = Self.categories.firstIndex(where: { $0.entries.contains { $0.emoji == selected } }),
              let position = Self.categories[index].entries.firstIndex(where: { $0.emoji == selected }) else { return }
        let column = position / Metrics.rows
        current = Self.categories[index].id
        scroll.scrollTo(x: Self.start(of: index) + CGFloat(max(0, column - Metrics.leadIn)) * Metrics.column)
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
                    current = category.id
                    jump = category.id
                    withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                        scroll.scrollTo(x: Self.start(of: index))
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
