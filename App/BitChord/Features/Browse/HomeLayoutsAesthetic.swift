import BitChordCore
import SwiftUI
import Theming

// Four expressive Home layouts. Like the others they draw the feed HomeScreen loads, in its order,
// with the same open and menu actions, and follow the theme (Neon Night pins its own night with
// Layout colours on). The first shelf is the layout's own opening; Recents follows it.
//
// - Shortcut Grid: chips that filter the opening, eight compact shortcut tiles two to a row, then
//   big square cards on every shelf.
// - Story Rings: round covers in glowing rings, then tall picture cards you swipe through.
// - Neon Night: near-black, covers framed in neon outlines, monospace labels and a pulsing dot.
// - Daily Mix Tiles: big colour-blocked tiles, the cover inset and a large number, two to a row.
// - Magazine Cover: the opening as a magazine cover with a masthead; shelves as article spreads.
// - Vinyl Wall: sleeves hung on a wall, each with its record peeking out above.
// - Minimal Mono: black and white only: grey covers, hairlines and large light type.

extension HomeStyle {
    /// The four expressive layouts, drawn by this file.
    var isAesthetic: Bool {
        switch self {
        case .storyRings: true
        default: false
        }
    }
}

private extension View {
    func aestheticCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, sideways: id != "heroCard", onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given.
private struct FillCover: View {
    let url: String?
    var pixels = ArtworkSize.card
    var body: some View {
        Color.clear.overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }.clipped()
    }
}

/// A horizontal run of cards with the page's gutter.
private struct AestheticRun<Card: View>: View {
    let items: [ShelfItem]
    var spacing: CGFloat = 14
    var paged = false
    @ViewBuilder let card: (Int, ShelfItem) -> Card

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .prefetchingCovers(after: position, in: items, ahead: 5, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }
}

private func cardSubtitle(_ item: ShelfItem) -> String { ShelfLocalization.cardSubtitle(item.subtitle) }

// MARK: - Headings

struct AestheticShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        Group {
            switch style {
            default:
                Text(title).font(.inter(22, .semibold, relativeTo: .body)).lineLimit(1)
            }
        }
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

// MARK: - Rows

struct AestheticShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    /// False for the rest of an opening's shelf, which carries on under that opening's own heading.
    var headed = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if headed { AestheticShelfHeader(style: style, shelf: shelf, index: index) }
            cards
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    @ViewBuilder
    private var cards: some View {
        switch style {
        case .storyRings:
            if shelf.items.allSatisfy(HomeStudioArrangement.isArtist) {
                StoryRingRun(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
            } else {
                AestheticRun(items: shelf.items, spacing: 12) { _, item in
                    StoryCard(item: item, width: 150, height: 220)
                        .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
        default: // Shortcut Grid: big square cards.
            AestheticRun(items: shelf.items, spacing: 14) { _, item in
                VStack(alignment: .leading, spacing: 7) {
                    FillCover(url: item.thumbnailUrl).frame(width: 164, height: 164)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(2)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(width: 164, alignment: .leading)
                .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

// MARK: - Story Rings

/// A ring of colour around a round cover, in the theme's accent turning through the hue wheel.
private struct StoryRing: View {
    let item: ShelfItem
    var side: CGFloat = 74
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let accent = theme.accentColor
        VStack(spacing: 6) {
            FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.row)
                .frame(width: side, height: side)
                .clipShape(Circle())
                .padding(4)
                .overlay {
                    Circle().strokeBorder(
                        AngularGradient(colors: [accent, .pink, .orange, .yellow, accent], center: .center),
                        lineWidth: 3)
                }
                .shadow(color: accent.opacity(0.45), radius: 8)
            Text(item.title).font(.inter(12, .medium, relativeTo: .caption)).lineLimit(1).frame(width: side + 8)
        }
        .contentShape(Rectangle())
    }
}

private struct StoryRingRun: View {
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    var id = "shelfCard"

    var body: some View {
        AestheticRun(items: items, spacing: 14) { _, item in
            StoryRing(item: item).aestheticCard(item, id: id, onOpen: onOpen, onMenu: onMenu)
        }
    }
}

/// A tall picture card, the title over a dark foot.
private struct StoryCard: View {
    let item: ShelfItem
    let width: CGFloat
    let height: CGFloat
    var pixels = ArtworkSize.card

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        FillCover(url: item.thumbnailUrl, pixels: pixels)
            .frame(width: width, height: height)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.inter(15, .semibold, relativeTo: .subheadline)).foregroundStyle(.white).lineLimit(2)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.white.opacity(0.8)).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .padding(.top, 40)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
            .contentShape(shape)
    }
}

// MARK: - Heroes

struct AestheticHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        switch style {
        case .storyRings:
            storyRings
        default:
            storyRings
        }
    }

    /// Rings for the first covers, then the shelf as tall cards one page at a time.
    private var storyRings: some View {
        let cardWidth = min(inner * 0.62, 250)
        return VStack(alignment: .leading, spacing: 0) {
            StoryRingRun(items: Array(shelf.items.prefix(12)), onOpen: onOpen, onMenu: onMenu, id: "heroCard")
                .padding(.vertical, 6)
            AestheticShelfHeader(style: style, shelf: shelf, index: 0).padding(.top, 8)
            AestheticRun(items: shelf.items, spacing: 12, paged: true) { _, item in
                StoryCard(item: item, width: cardWidth, height: cardWidth * 1.5, pixels: ArtworkSize.header)
                    .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                    .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Every mix as a tile, two rows that slide sideways together.
    private var dailyMix: some View {
        let tileHeight: CGFloat = 196
        return VStack(alignment: .leading, spacing: 0) {
            AestheticShelfHeader(style: style, shelf: shelf, index: 0)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: [GridItem(.fixed(tileHeight), spacing: 12), GridItem(.fixed(tileHeight), spacing: 12)], spacing: 12) {
                    ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                        MixTile(item: item, number: position + 1, width: 156, height: tileHeight)
                            .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                            .prefetchingCovers(after: position, in: shelf.items, ahead: 8, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .frame(height: tileHeight * 2 + 12)
            .scrollClipDisabled()
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// A magazine cover per release, swiped through one at a time: masthead, the release's title as
    /// the headline, and the next releases as cover lines.
    private var magazine: some View {
        let width = inner * 0.9
        let height = width * 1.28
        return AestheticRun(items: shelf.items, spacing: 14, paged: true) { position, item in
            let lines = Array(shelf.items.dropFirst(position + 1).prefix(3))
            ZStack(alignment: .topLeading) {
                FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.header).frame(width: width, height: height)
                LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("VELORA").font(.system(size: 42, weight: .black, design: .serif)).tracking(1)
                        Spacer()
                        Text(String(format: "NO. %02d", position + 1)).font(.inter(10, .semibold, relativeTo: .body)).tracking(1.5)
                    }
                    Text(ShelfLocalization.title(shelf.title).uppercased()).font(.inter(11, .semibold, relativeTo: .body)).tracking(2).opacity(0.85)
                    Spacer(minLength: 12)
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                            Text(line.title).font(.system(size: 13, weight: .semibold, design: .serif)).lineLimit(1)
                                .padding(.leading, 8)
                                .overlay(alignment: .leading) { Rectangle().fill(.white).frame(width: 2) }
                        }
                    }
                    .frame(maxWidth: width * 0.62, alignment: .leading)
                    Spacer(minLength: 12)
                    Text(item.title).font(.system(size: 32, weight: .bold, design: .serif)).lineLimit(3).minimumScaleFactor(0.7)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub).font(.system(size: 14, design: .serif)).italic().lineLimit(1).opacity(0.9) }
                }
                .foregroundStyle(.white)
                .padding(18)
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
            .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Every sleeve hung on the wall in two rows that slide sideways together.
    private var vinylWall: some View {
        let side: CGFloat = 150
        let rowHeight = side * 1.16 + 28
        return VStack(alignment: .leading, spacing: 0) {
            AestheticShelfHeader(style: style, shelf: shelf, index: 0)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: [GridItem(.fixed(rowHeight), spacing: 14), GridItem(.fixed(rowHeight), spacing: 14)], spacing: 14) {
                    ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                        VStack(alignment: .leading, spacing: 4) {
                            VinylSleeve(item: item, side: side, pixels: ArtworkSize.card)
                            Text(item.title).font(.inter(12, .medium, relativeTo: .caption)).lineLimit(1)
                        }
                        .frame(width: side, alignment: .leading)
                        .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 8, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .frame(height: rowHeight * 2 + 14)
            .scrollClipDisabled()
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Large grey covers with light lowercase titles, swiped through one at a time.
    private var minimalMono: some View {
        let width = inner * 0.86
        return VStack(alignment: .leading, spacing: 0) {
            Text(ShelfLocalization.title(shelf.title).lowercased()).font(.inter(13, .regular, relativeTo: .body)).tracking(1)
                .foregroundStyle(.secondary)
                .padding(.horizontal, BrowseMetrics.gutter)
                .padding(.bottom, 10)
            AestheticRun(items: shelf.items, spacing: 16, paged: true) { _, item in
                VStack(alignment: .leading, spacing: 10) {
                    FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.header).frame(width: width, height: width * 0.75).grayscale(1)
                    Rectangle().fill(Color.primary.opacity(0.25)).frame(width: width, height: 0.5)
                    Text(item.title.lowercased()).font(.inter(28, .light, relativeTo: .body)).lineLimit(2).frame(width: width, alignment: .leading)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub.lowercased()).font(.inter(13, .light, relativeTo: .body)).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(width: width, alignment: .leading)
                .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }
}

// MARK: - Daily Mix Tiles and Vinyl Wall parts

/// A colour block with a big number, the cover inset at a slight tilt and the title at the foot.
private struct MixTile: View {
    let item: ShelfItem
    let number: Int
    let width: CGFloat
    let height: CGFloat

    /// Six block colours, taken in turn.
    static let colors: [Color] = [
        Color(red: 0.11, green: 0.6, blue: 0.45), Color(red: 0.86, green: 0.33, blue: 0.2), Color(red: 0.32, green: 0.3, blue: 0.82),
        Color(red: 0.84, green: 0.62, blue: 0.12), Color(red: 0.78, green: 0.22, blue: 0.48), Color(red: 0.13, green: 0.48, blue: 0.75),
    ]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let cover = width * 0.56
        ZStack(alignment: .topLeading) {
            Self.colors[(number - 1) % Self.colors.count]
            Text(String(format: "%02d", number)).font(.system(size: width * 0.26, weight: .black)).foregroundStyle(.white.opacity(0.9))
                .padding(10)
            FillCover(url: item.thumbnailUrl).frame(width: cover, height: cover)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                .rotationEffect(.degrees(6))
                .offset(x: width - cover - 8, y: height * 0.2)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.inter(15, .bold, relativeTo: .subheadline)).lineLimit(2)
            }
            .foregroundStyle(.white)
            .frame(width: width - 20, height: height - 12, alignment: .bottomLeading)
            .padding(.leading, 10)
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .contentShape(shape)
    }
}

/// A square sleeve with its black record peeking out above it.
private struct VinylSleeve: View {
    let item: ShelfItem
    let side: CGFloat
    var pixels = ArtworkSize.card

    var body: some View {
        let peek = side * 0.16
        ZStack(alignment: .top) {
            Circle()
                .fill(RadialGradient(colors: [Color(white: 0.22), Color(white: 0.04)], center: .center, startRadius: 0, endRadius: side * 0.46))
                .overlay { Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1).padding(side * 0.08) }
                .overlay { Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1).padding(side * 0.16) }
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.2))
                .overlay(Circle().fill(Color(red: 0.93, green: 0.3, blue: 0.3)).frame(width: side * 0.2))
                .frame(width: side * 0.9, height: side * 0.9)
            FillCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
                .padding(.top, peek)
        }
        .frame(width: side, height: side + peek)
        .contentShape(Rectangle())
    }
}
