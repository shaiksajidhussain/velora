import BitChordCore
import SwiftUI

// The Home openings and shelves of the eight design lines. The Library's line layouts draw the same
// rows, so a line reads the same on both pages. Same feed, same open and menu actions.

extension HomeStyle {
    var line: DesignLine? { DesignLine.allCases.first { $0.home == self } }
}

// MARK: - Pieces

/// A cover in the line's cut.
struct LineCover: View {
    let line: DesignLine
    let url: String?
    var corner: CGFloat = 10
    var pixels = ArtworkSize.card

    var body: some View {
        let radius: CGFloat = line == .brutal ? 0 : corner
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if line == .brutal { Rectangle().strokeBorder(Color.primary, lineWidth: 3) }
            }
            .grayscale(line.greyscale ? 1 : 0)
    }
}

private extension View {
    func lineItem(_ item: ShelfItem, id: String = "shelfCard", onOpen: @escaping (ShelfItem) -> Void,
                  onMenu: ((ShelfItem) -> Void)?) -> some View {
        contentShape(Rectangle())
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

private func subtitle(_ item: ShelfItem) -> String { ShelfLocalization.cardSubtitle(item.subtitle) }

/// The Neo Brutalism block colours, dark ink on each.
private let brutalBlocks: [UInt32] = [0x8AB4FF, 0xC6FF3D, 0xFF8FD0]

/// One item as the line lists it.
struct LineRow: View {
    let line: DesignLine
    let item: ShelfItem
    let position: Int

    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        switch line {
        case .dot:
            HStack(spacing: 12) {
                number.frame(width: 30, alignment: .leading).foregroundStyle(position == 0 ? theme.accentColor : .primary)
                LineCover(line: line, url: item.thumbnailUrl, corner: position % 2 == 0 ? 26 : 12).frame(width: 52, height: 52)
                text(.subheadline.weight(.bold))
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) {
                Line().stroke(Color.primary.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 6])).frame(height: 2)
            }
        case .brutal:
            HStack(spacing: 12) {
                text(.headline.weight(.heavy))
                LineCover(line: line, url: item.thumbnailUrl).frame(width: 64, height: 64)
                    .rotationEffect(.degrees(position % 2 == 0 ? 5 : -5))
            }
            .foregroundStyle(.black)
            .environment(\.colorScheme, .light)
            .padding(14)
            .lineSurface(line, fill: RGB(hex: brutalBlocks[position % brutalBlocks.count]).color)
        default:
            HStack(spacing: 12) {
                LineCover(line: line, url: item.thumbnailUrl, corner: 14).frame(width: 46, height: 46)
                text(.subheadline.weight(.semibold))
                Image(systemName: item.videoId == nil ? "chevron.right" : "play.circle.fill")
                    .foregroundStyle(theme.accentColor).accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var number: some View {
        DotText(text: String(format: "%02d", position + 1), height: 15)
    }

    private func text(_ font: Font) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title).font(font).lineLimit(1)
            if !subtitle(item).isEmpty { Text(subtitle(item)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A horizontal rule, for dotted and dashed strokes.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}

/// Items as a column in the line's way: what a song shelf and a Library shelf both are.
struct LineList: View {
    let line: DesignLine
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    var id = "shelfCard"
    /// The number of the first row, on a sideways page.
    var start = 0
    /// Off on a sideways page, which already sits inside the gutter.
    var inset = true

    var body: some View {
        let rows = VStack(spacing: line == .brutal ? 16 : 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                LineRow(line: line, item: item, position: start + position)
                    .lineItem(item, id: id, onOpen: onOpen, onMenu: onMenu)
            }
        }
        Group {
            switch line {
            case .dot: rows
            case .brutal: rows.padding(.trailing, 5)
            default: rows.padding(.vertical, 6).lineSurface(line)
            }
        }
        .padding(.horizontal, inset ? BrowseMetrics.gutter : 0)
    }
}

struct LineShelfHeader: View {
    let line: DesignLine
    let shelf: HomeShelf

    var body: some View {
        line.heading(ShelfLocalization.title(shelf.title), size: line == .dot ? 18 : 22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 8)
            .padding(.bottom, 12)
    }
}

struct LineShelfRow: View {
    let line: DesignLine
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        let perPage = shelf.isMostlySongs ? 5 : line == .brutal ? 3 : 4
        VStack(alignment: .leading, spacing: 0) {
            LineShelfHeader(line: line, shelf: shelf)
            // The whole shelf, a full-width page at a time sideways.
            SidewaysPages(items: shelf.items, perPage: perPage, pageWidth: BrowseMetrics.pageWidth(width),
                          spacing: BrowseMetrics.gutter * 2) { start, page in
                LineList(line: line, items: page, onOpen: onOpen, onMenu: onMenu, start: start, inset: false)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }
}

// MARK: - Openings

struct LineHomeHero: View {
    let line: DesignLine
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.homeLikedShelf) private var liked

    private var inner: CGFloat { max(width - BrowseMetrics.gutter * 2, 200) }
    private var lead: ShelfItem? { shelf.items.first }
    private func pick(_ index: Int) -> ShelfItem? { shelf.items.indices.contains(index) ? shelf.items[index] : nil }
    private var song: Song? { model.player.currentSong }
    private var hour: Int { Calendar.current.component(.hour, from: .now) }

    /// How much of the first shelf the opening shows.
    private var shown: Int {
        switch line {
        case .dot: DotHomeOpening.heroCount
        case .brutal: 3
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if line == .dot {
                DotHomeOpening(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
            } else {
                VStack(alignment: .leading, spacing: 14) { brutal }
                    .padding(.horizontal, BrowseMetrics.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 22)
            }
            let rest = Array(shelf.items.dropFirst(shown))
            if !rest.isEmpty {
                LineShelfRow(line: line, shelf: HomeShelf(title: shelf.title, items: rest, subtitle: shelf.subtitle), width: width,
                             onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    private func play(_ item: ShelfItem?, size: CGFloat, symbol: String = "play.fill") -> some View {
        LineKey(line: line, symbol: symbol, label: item.map { "Play \($0.title)" } ?? "Play", size: size, primary: true) {
            if let item { onOpen(item) }
        }
    }

    // MARK: Neo Brutalism

    @ViewBuilder
    private var brutal: some View {
        line.heading("VELORA*", size: 36)
        VStack(alignment: .leading, spacing: 12) {
            Text("PRESS PLAY\nON TODAY").font(.system(size: 36, weight: .black)).accessibilityAddTraits(.isHeader)
            HStack {
                Text("\(shelf.items.count) fresh picks").fontWeight(.bold)
                Spacer()
                play(lead, size: 56)
            }
        }
        .foregroundStyle(theme.onAccent)
        .padding(16)
        .lineSurface(line, fill: theme.accentColor)
        HStack(alignment: .top, spacing: 16) {
            if let lead {
                VStack(alignment: .leading, spacing: 6) {
                    LineCover(line: line, url: lead.thumbnailUrl).aspectRatio(1, contentMode: .fit)
                    Text(lead.title).font(.subheadline.weight(.heavy)).lineLimit(1)
                }
                .padding(10)
                .frame(width: inner * 0.56)
                .lineSurface(line)
                .lineItem(lead, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            }
            VStack(spacing: 16) {
                ForEach(1..<3, id: \.self) { index in
                    if let item = pick(index) {
                        Text(item.title.uppercased())
                            .font(.system(size: 15, weight: .black))
                            .lineLimit(3)
                            .foregroundStyle(.black)
                            .padding(10)
                            .frame(maxWidth: .infinity, minHeight: inner * 0.27, alignment: .topLeading)
                            .lineSurface(line, fill: RGB(hex: brutalBlocks[index == 1 ? 0 : 2]).color)
                            .rotationEffect(.degrees(index == 1 ? 2 : -2))
                            .lineItem(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
        }
        .padding(.trailing, 5)
    }

}

// MARK: - Library

/// A Library shelf in a line's layout.
struct LineLibraryShelf: View {
    let line: DesignLine
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void

    var body: some View {
        LineList(line: line, items: items, onOpen: onOpen, onMenu: onLongPress, id: "libraryCard")
    }
}
