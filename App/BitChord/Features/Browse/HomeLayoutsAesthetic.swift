import BitChordCore
import SwiftUI
import Theming

// Four expressive Home layouts. Like the others they draw the feed HomeScreen loads, in its order,
// with the same open and menu actions, and follow the theme (Neon Night pins its own night with
// Layout colours on). The first shelf is the layout's own opening; Recents follows it.
//
// - Shortcut Grid: chips that filter the opening, eight compact shortcut tiles two to a row, then
//   big square cards on every shelf.
// - Mood Gradient: every shelf on a band of colour taken from its first cover, large rounded cards.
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
        case .shortcutGrid, .moodGradient, .storyRings, .neonNight, .dailyMixTiles, .magazineCover, .vinylWall, .minimalMono: true
        default: false
        }
    }
}

private extension View {
    func aestheticCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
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
            case .neonNight:
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(format: "// %02d", index + 1))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(style.accent(in: theme))
                    Text(title.uppercased())
                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .shadow(color: style.accent(in: theme).opacity(0.45), radius: 6)
                }
            case .moodGradient:
                Text(title).font(.system(size: 26, weight: .heavy)).lineLimit(2)
            case .magazineCover:
                VStack(alignment: .leading, spacing: 2) {
                    Text("FEATURE · \(index + 1)").font(.system(size: 11, weight: .bold)).tracking(2).foregroundStyle(.secondary)
                    Text(title).font(.system(size: 28, weight: .bold, design: .serif)).lineLimit(2)
                }
            case .minimalMono:
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle().fill(Color.primary.opacity(0.25)).frame(height: 0.5)
                    Text(title.lowercased()).font(.system(size: 24, weight: .light)).lineLimit(1)
                }
            case .dailyMixTiles:
                Text(title).font(.system(size: 22, weight: .heavy)).lineLimit(1)
            default:
                Text(title).font(.system(size: 22, weight: .bold)).lineLimit(1)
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

    var body: some View {
        switch style {
        case .moodGradient:
            MoodBand(shelf: shelf, index: index, width: width, lead: false, onOpen: onOpen, onMenu: onMenu)
        default:
            VStack(alignment: .leading, spacing: 0) {
                AestheticShelfHeader(style: style, shelf: shelf, index: index)
                cards
            }
            .padding(.bottom, BrowseMetrics.shelfBottom)
        }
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
        case .neonNight:
            AestheticRun(items: shelf.items, spacing: 16) { _, item in
                NeonCard(item: item, side: 148)
                    .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        case .dailyMixTiles:
            AestheticRun(items: shelf.items, spacing: 12) { position, item in
                MixTile(item: item, number: position + 1, width: 156, height: 196)
                    .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        case .magazineCover:
            AestheticRun(items: shelf.items, spacing: 18) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    FillCover(url: item.thumbnailUrl).frame(width: 210, height: 150).clipped()
                    Text(item.title).font(.system(size: 17, weight: .semibold, design: .serif)).lineLimit(2)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text("By \(sub)").font(.system(size: 13, design: .serif)).italic().foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(width: 210, alignment: .leading)
                .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        case .vinylWall:
            AestheticRun(items: shelf.items, spacing: 14) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    VinylSleeve(item: item, side: 140)
                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                .frame(width: 140, alignment: .leading)
                .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        case .minimalMono:
            AestheticRun(items: shelf.items, spacing: 16) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    FillCover(url: item.thumbnailUrl).frame(width: 128, height: 128).grayscale(1)
                    Text(item.title.lowercased()).font(.system(size: 14, weight: .light)).lineLimit(2)
                }
                .frame(width: 128, alignment: .leading)
                .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        default: // Shortcut Grid: big square cards.
            AestheticRun(items: shelf.items, spacing: 14) { _, item in
                VStack(alignment: .leading, spacing: 7) {
                    FillCover(url: item.thumbnailUrl).frame(width: 164, height: 164)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(width: 164, alignment: .leading)
                .aestheticCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

// MARK: - Shortcut Grid

/// The opening: filter chips over eight shortcut tiles, two to a row, then the rest as big squares.
private struct ShortcutGridHero: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", songs = "Songs", collections = "Albums & playlists"
        var id: String { rawValue }
        func keeps(_ item: ShelfItem) -> Bool {
            switch self {
            case .all: true
            case .songs: item.videoId != nil
            case .collections: item.videoId == nil
            }
        }
    }

    @State private var filter = Filter.all
    @Environment(\.appearanceTheme) private var theme

    private var shown: [ShelfItem] {
        let kept = shelf.items.filter(filter.keeps)
        return kept.isEmpty ? shelf.items : kept
    }

    var body: some View {
        let inner = width - BrowseMetrics.gutter * 2
        let tileWidth = (inner - 8) / 2
        let tiles = Array(shown.prefix(8))
        let rest = Array(shown.dropFirst(8))
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Filter.allCases) { option in
                        let on = option == filter
                        Button { withAnimation(.snappy) { filter = option } } label: {
                            Text(option.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(Capsule().fill(on ? theme.accentColor : Color.primary.opacity(0.08)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .accessibilityIdentifier("shortcutGrid.filter.\(option)")
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            Text(ShelfLocalization.title(shelf.title)).font(.system(size: 22, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrowseMetrics.gutter)
            LazyVGrid(columns: [GridItem(.fixed(tileWidth), spacing: 8), GridItem(.fixed(tileWidth), spacing: 8)], spacing: 8) {
                ForEach(Array(tiles.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 10) {
                        FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 56, height: 56)
                        Text(item.title).font(.footnote.weight(.bold)).lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.trailing, 8)
                    .frame(width: tileWidth, height: 56)
                    .background(Color.primary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            if !rest.isEmpty {
                AestheticShelfRow(style: .shortcutGrid, shelf: HomeShelf(title: "", items: rest), index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
                    .padding(.top, -20) // no heading of its own: the cards sit under the grid
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
        .sensoryFeedback(.selection, trigger: filter)
    }
}

// MARK: - Mood Gradient

/// A shelf on a band of its first cover's colour, fading into the page.
private struct MoodBand: View {
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let lead: Bool
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ArtworkPaletteReader(artwork: shelf.items.first?.thumbnailUrl) { palette in
            VStack(alignment: .leading, spacing: 0) {
                AestheticShelfHeader(style: .moodGradient, shelf: shelf, index: index)
                    .padding(.top, 10)
                let side: CGFloat = lead ? min(width * 0.7, 280) : 184
                AestheticRun(items: shelf.items, spacing: 14, paged: lead) { _, item in
                    VStack(alignment: .leading, spacing: 8) {
                        FillCover(url: item.thumbnailUrl, pixels: lead ? ArtworkSize.header : ArtworkSize.card)
                            .frame(width: side, height: side)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
                        Text(item.title).font(lead ? .headline.weight(.bold) : .subheadline.weight(.bold)).lineLimit(1)
                        let sub = cardSubtitle(item)
                        if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    .frame(width: side, alignment: .leading)
                    .aestheticCard(item, id: lead ? "heroCard" : "shelfCard", onOpen: onOpen, onMenu: onMenu)
                }
                .padding(.bottom, 18)
            }
            .background {
                LinearGradient(colors: [RGB(palette.accent).color.opacity(scheme == .dark ? 0.55 : 0.32), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .padding(.horizontal, 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom - 8)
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
            Text(item.title).font(.caption.weight(.medium)).lineLimit(1).frame(width: side + 8)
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
                    Text(item.title).font(.subheadline.weight(.bold)).foregroundStyle(.white).lineLimit(2)
                    let sub = cardSubtitle(item)
                    if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.white.opacity(0.8)).lineLimit(1) }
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

// MARK: - Neon Night

/// A cover framed in a neon outline with a soft glow.
private struct NeonCard: View {
    let item: ShelfItem
    let side: CGFloat
    var pixels = ArtworkSize.card
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let glow = HomeStyle.neonNight.accent(in: theme)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            FillCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: side, height: side)
                .clipShape(shape)
                .overlay(shape.strokeBorder(glow, lineWidth: 1.5))
                .shadow(color: glow.opacity(0.55), radius: 10)
            Text(item.title.uppercased())
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .lineLimit(1)
            let sub = cardSubtitle(item)
            if !sub.isEmpty {
                Text(sub).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(width: side, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The small dot that pulses beside Neon Night's opening heading (still with Reduce Motion).
private struct NeonPulse: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle().fill(color).frame(width: 9, height: 9)
            .phaseAnimator(reduceMotion ? [false] : [false, true]) { dot, bright in
                dot.shadow(color: color, radius: bright ? 8 : 2).opacity(bright ? 1 : 0.55)
            } animation: { _ in .easeInOut(duration: 1.1) }
            .accessibilityHidden(true)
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
        case .shortcutGrid:
            ShortcutGridHero(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case .moodGradient:
            MoodBand(shelf: shelf, index: 0, width: width, lead: true, onOpen: onOpen, onMenu: onMenu)
        case .storyRings:
            storyRings
        case .dailyMixTiles:
            dailyMix
        case .magazineCover:
            magazine
        case .vinylWall:
            vinylWall
        case .minimalMono:
            minimalMono
        default:
            neonNight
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

    /// One large neon-framed cover, then the rest of the shelf as a numbered monospace list.
    private var neonNight: some View {
        let glow = style.accent(in: theme)
        let first = shelf.items[0]
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                NeonPulse(color: glow)
                Text("NOW · \(ShelfLocalization.title(shelf.title).uppercased())")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            NeonCard(item: first, side: inner, pixels: ArtworkSize.header)
                .aestheticCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                .padding(.horizontal, BrowseMetrics.gutter)
            VStack(spacing: 0) {
                ForEach(Array(shelf.items.dropFirst().prefix(5).enumerated()), id: \.offset) { position, item in
                    HStack(spacing: 12) {
                        Text(String(format: "%02d", position + 2))
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(glow)
                        FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(glow.opacity(0.6), lineWidth: 1))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.system(size: 14, weight: .semibold, design: .monospaced)).lineLimit(1)
                            Text(cardSubtitle(item)).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    Rectangle().fill(glow.opacity(0.25)).frame(height: 0.5)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Six mix tiles, two to a row.
    private var dailyMix: some View {
        let tileWidth = (inner - 12) / 2
        return VStack(alignment: .leading, spacing: 0) {
            AestheticShelfHeader(style: style, shelf: shelf, index: 0)
            LazyVGrid(columns: [GridItem(.fixed(tileWidth), spacing: 12), GridItem(.fixed(tileWidth), spacing: 12)], spacing: 12) {
                ForEach(Array(shelf.items.prefix(6).enumerated()), id: \.offset) { position, item in
                    MixTile(item: item, number: position + 1, width: tileWidth, height: tileWidth * 1.2)
                        .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// A magazine cover: masthead, the lead's title as the headline, cover lines down the side.
    private var magazine: some View {
        let first = shelf.items[0]
        let height = inner * 1.28
        return ZStack(alignment: .topLeading) {
            FillCover(url: first.thumbnailUrl, pixels: ArtworkSize.header).frame(width: inner, height: height)
            LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("VELORA").font(.system(size: 46, weight: .black, design: .serif)).tracking(1)
                    Spacer()
                    Text(Date.now.formatted(.dateTime.month(.abbreviated).year()).uppercased())
                        .font(.system(size: 10, weight: .bold)).tracking(1.5)
                }
                Text(ShelfLocalization.title(shelf.title).uppercased()).font(.system(size: 11, weight: .bold)).tracking(2).opacity(0.85)
                Spacer(minLength: 12)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(shelf.items.dropFirst().prefix(3).enumerated()), id: \.offset) { _, item in
                        Text(item.title).font(.system(size: 13, weight: .semibold, design: .serif)).lineLimit(1)
                            .padding(.leading, 8)
                            .overlay(alignment: .leading) { Rectangle().fill(.white).frame(width: 2) }
                    }
                }
                .frame(maxWidth: inner * 0.6, alignment: .leading)
                Spacer(minLength: 12)
                Text(first.title).font(.system(size: 34, weight: .bold, design: .serif)).lineLimit(3).minimumScaleFactor(0.7)
                let sub = cardSubtitle(first)
                if !sub.isEmpty { Text(sub).font(.system(size: 14, design: .serif)).italic().lineLimit(1).opacity(0.9) }
            }
            .foregroundStyle(.white)
            .padding(18)
        }
        .frame(width: inner, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        .aestheticCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Sleeves hung three to a row on a wall, the lead one twice the size.
    private var vinylWall: some View {
        let unit = (inner - 24) / 3
        let items = Array(shelf.items.prefix(7))
        return VStack(alignment: .leading, spacing: 0) {
            AestheticShelfHeader(style: style, shelf: shelf, index: 0)
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VinylSleeve(item: items[0], side: unit * 2 + 12, pixels: ArtworkSize.header)
                        .aestheticCard(items[0], id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    VStack(spacing: 12) {
                        ForEach(Array(items.dropFirst().prefix(2).enumerated()), id: \.offset) { _, item in
                            VinylSleeve(item: item, side: unit).aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        }
                    }
                }
                HStack(spacing: 12) {
                    ForEach(Array(items.dropFirst(3).prefix(3).enumerated()), id: \.offset) { _, item in
                        VinylSleeve(item: item, side: unit).aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 14)
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// One grey cover, then the shelf as a list of large light titles under hairlines.
    private var minimalMono: some View {
        let first = shelf.items[0]
        return VStack(alignment: .leading, spacing: 0) {
            Text(ShelfLocalization.title(shelf.title).lowercased()).font(.system(size: 13, weight: .regular)).tracking(1)
                .foregroundStyle(.secondary)
                .padding(.horizontal, BrowseMetrics.gutter)
                .padding(.bottom, 10)
            VStack(alignment: .leading, spacing: 10) {
                FillCover(url: first.thumbnailUrl, pixels: ArtworkSize.header).frame(width: inner, height: inner * 0.75).grayscale(1)
                Text(first.title.lowercased()).font(.system(size: 30, weight: .light)).lineLimit(2)
            }
            .aestheticCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            .padding(.horizontal, BrowseMetrics.gutter)
            VStack(spacing: 0) {
                ForEach(Array(shelf.items.dropFirst().prefix(4).enumerated()), id: \.offset) { _, item in
                    Rectangle().fill(Color.primary.opacity(0.2)).frame(height: 0.5)
                    HStack(spacing: 12) {
                        Text(item.title.lowercased()).font(.system(size: 20, weight: .light)).lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        FillCover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 40, height: 40).grayscale(1)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                    .aestheticCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 12)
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
                Text(item.title).font(.subheadline.weight(.heavy)).lineLimit(2)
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
