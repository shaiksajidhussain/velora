import BitChordCore
import SwiftUI

// Two Home layouts in the manner of the big streaming apps. Like the others they draw the feed
// HomeScreen loads, in its order, with the same open and menu actions, and follow the theme.
// Nothing here moves by itself.
//
// - Top Picks: the first shelf as tall picture cards with their text at the foot, the rest as rows
//   of square covers with the title and artist under each, every shelf headed "Title ›".
// - Quick Picks: song rows four to a column, paged sideways; collections as a two-row grid of
//   small covers; the rest as larger squares. Every heading carries a small label above it.

extension HomeStyle {
    /// The two streaming-style layouts, drawn by this file.
    var isStreaming: Bool { self == .topPicks || self == .quickPicks }
}

private extension View {
    func streamingCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given.
private struct StreamCover: View {
    let url: String?
    var pixels = ArtworkSize.card
    var body: some View {
        Color.clear.overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }.clipped()
    }
}

/// A horizontal run of cards with the page's gutter.
private struct StreamRun<Card: View>: View {
    let items: [ShelfItem]
    var spacing: CGFloat = 12
    var ahead = 6
    @ViewBuilder let card: (Int, ShelfItem) -> Card

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .prefetchingCovers(after: position, in: items, ahead: ahead, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

// MARK: - Headings

struct StreamingShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        let subtitle = shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle)
        Group {
            if style == .topPicks {
                HStack(spacing: 4) {
                    Text(title).font(.title3.weight(.bold)).lineLimit(1)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .accessibilityAddTraits(.isHeader)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    if let subtitle {
                        Text(subtitle.uppercased()).font(.caption.weight(.semibold)).tracking(0.6).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Text(title).font(.system(size: 24, weight: .bold)).lineLimit(2).accessibilityAddTraits(.isHeader)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

// MARK: - Rows

struct StreamingShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StreamingShelfHeader(style: style, shelf: shelf, index: index)
            if style == .topPicks { squares(side: 150) } else { quickPicks }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Quick Picks' shelves: songs as row columns; otherwise a two-row grid of small covers on
    /// alternate shelves, and larger squares between them.
    @ViewBuilder
    private var quickPicks: some View {
        if shelf.isMostlySongs {
            SongColumns(items: shelf.items, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if index.isMultiple(of: 2) {
            SmallCoverGrid(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
        } else {
            squares(side: 168)
        }
    }

    private func squares(side: CGFloat) -> some View {
        StreamRun(items: shelf.items, spacing: style == .topPicks ? 12 : 14) { _, item in
            VStack(alignment: .leading, spacing: 6) {
                StreamCover(url: item.thumbnailUrl).frame(width: side, height: side)
                    .clipShape(RoundedRectangle(cornerRadius: style == .topPicks ? 8 : 6, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: style == .topPicks ? 8 : 6, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                Text(item.title).font(.subheadline.weight(.medium)).lineLimit(2)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(width: side, alignment: .leading)
            .streamingCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
        }
    }
}

extension HomeShelf {
    /// Whether the shelf is songs (things that play) rather than albums, playlists or artists.
    var isMostlySongs: Bool {
        guard !items.isEmpty else { return false }
        return items.filter { $0.videoId != nil }.count * 2 > items.count
    }
}

/// Songs four to a column, the columns paged sideways with the next one peeking in.
private struct SongColumns: View {
    let items: [ShelfItem]
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        SidewaysPages(items: items, perPage: 4, pageWidth: BrowseMetrics.pageWidth(width) - 28, spacing: 16) { _, page in
            VStack(spacing: 4) {
                ForEach(Array(page.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 12) {
                        StreamCover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if let onMenu {
                            Button { onMenu(item) } label: {
                                Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                                    .frame(width: 32, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("More for \(item.title)")
                        }
                    }
                    .contentShape(Rectangle())
                    .streamingCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
    }
}

/// Small covers in two rows, sliding sideways together.
private struct SmallCoverGrid: View {
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    private let side: CGFloat = 104

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: [GridItem(.fixed(side + 40), spacing: 12), GridItem(.fixed(side + 40), spacing: 12)], spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    VStack(alignment: .leading, spacing: 5) {
                        StreamCover(url: item.thumbnailUrl).frame(width: side, height: side)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        Text(item.title).font(.caption.weight(.semibold)).lineLimit(2)
                    }
                    .frame(width: side, height: side + 40, alignment: .topLeading)
                    .streamingCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                    .prefetchingCovers(after: position, in: items, ahead: 8, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

// MARK: - Heroes

struct StreamingHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if style == .topPicks {
                Text(ShelfLocalization.title(shelf.title)).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, BrowseMetrics.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                picks
            } else {
                StreamingShelfHeader(style: style, shelf: shelf, index: 0)
                SongColumns(items: shelf.items, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Tall picture cards: the cover filling the card, the kind, title and credit at its foot.
    private var picks: some View {
        let cardWidth = min(inner * 0.66, 260)
        let cardHeight = cardWidth * 1.34
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    PickCard(item: item, eyebrow: shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle),
                             width: cardWidth, height: cardHeight)
                        .streamingCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 2, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }
}

/// One Top Picks card. The foot takes the cover's own colour: a small copy of the cover stretched
/// and blurred under the text, so every card is tinted by its picture.
private struct PickCard: View {
    let item: ShelfItem
    let eyebrow: String?
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let foot = height - width
        VStack(spacing: 0) {
            StreamCover(url: item.thumbnailUrl, pixels: ArtworkSize.header).frame(width: width, height: width)
            VStack(alignment: .leading, spacing: 2) {
                if let eyebrow { Text(eyebrow).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1) }
                Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.white.opacity(0.8)).lineLimit(2) }
            }
            .frame(width: width - 28, height: foot, alignment: .leading)
            .padding(.horizontal, 14)
            .background {
                ArtworkImage(item.thumbnailUrl, pixels: 48, cornerRadius: 0)
                    .scaleEffect(x: 1, y: -1)
                    .blur(radius: 18, opaque: true)
                    .overlay(Color.black.opacity(0.28))
                    .clipped()
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        .contentShape(shape)
    }
}
