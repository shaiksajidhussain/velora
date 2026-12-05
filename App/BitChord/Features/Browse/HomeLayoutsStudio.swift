import BitChordCore
import InnerTube
import SwiftUI

// The six Phase 4 Home layouts. Like the others they draw the feed HomeScreen loads, in its order, with
// the same open and menu actions. They differ in structure, not colour: each follows the theme, and
// nothing here moves by itself (Coverflow's depth follows the finger's scroll and rests with it).
//
// - Editorial Studio: a dated front page, one lead story, numbered lists under hairlines, serif type.
// - Cover Stories: one release per card, near full screen, paged sideways.
// - Compact Daily: the most on one screen: a shortcut grid and list rows, no hero art.
// - Modular Bento: tiles of different sizes in a grid.
// - Artist First: round portraits, artist names before titles.
// - Coverflow: a cover stage with depth while swiping, then compact shelves.

extension HomeStyle {
    /// The six Phase 4 layouts, drawn by this file.
    var isStudio: Bool {
        switch self {
        case .editorialStudio, .coverStories, .compactDaily, .modularBento, .artistFirst, .coverflow: true
        default: false
        }
    }
}

extension ShelfItem {
    /// The artist a card credits ("Song • Artist" → "Artist"), or its own title when it is an artist.
    var creditedArtist: String {
        let artist = InnerTubeParser.artistFromSubtitle(subtitle)
        return artist.isEmpty ? title : artist
    }
}

/// A card's gestures and accessibility, shared by every Studio tile.
private extension View {
    func studioCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given (the frame comes from the layout).
private struct Cover: View {
    let url: String?
    var pixels = ArtworkSize.card

    var body: some View {
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipped()
    }
}

/// A thin rule across the gutter, in the theme's hairline.
private struct Hairline: View {
    @Environment(\.appearanceTheme) private var theme
    var body: some View {
        Rectangle().fill(theme.hairline).frame(height: 0.5).padding(.horizontal, BrowseMetrics.gutter)
    }
}

/// A shelf cut into pages laid side by side: each page the section exactly as it was drawn before,
/// the next page waiting past the right edge, settling one page at a time. Nothing moves until the
/// finger does.
struct SidewaysPages<Page: View>: View {
    let items: [ShelfItem]
    let perPage: Int
    let pageWidth: CGFloat
    var spacing: CGFloat = 14
    @ViewBuilder let page: (_ start: Int, _ items: [ShelfItem]) -> Page

    var body: some View {
        let starts = Array(stride(from: 0, to: items.count, by: max(perPage, 1)))
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(starts, id: \.self) { start in
                    page(start, Array(items[start..<min(start + perPage, items.count)]))
                        .frame(width: pageWidth, alignment: .topLeading)
                        .prefetchingCovers(after: start, in: items, ahead: perPage * 2, pixels: ArtworkSize.row) { [$0.thumbnailUrl] }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }
}

extension BrowseMetrics {
    /// A sideways page's width: the same gutter-to-gutter width the section always had.
    static func pageWidth(_ width: CGFloat) -> CGFloat { width - gutter * 2 }
}

// MARK: - Headings

struct StudioShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        let subtitle = shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle)
        Group {
            switch style {
            case .editorialStudio:
                VStack(alignment: .leading, spacing: 6) {
                    Rectangle().fill(Color.primary.opacity(0.85)).frame(height: 1.5).padding(.bottom, 6)
                    if let subtitle { Eyebrow(subtitle, color: theme.accentColor) }
                    Text(title).displayFont(24, weight: .semibold).accessibilityAddTraits(.isHeader)
                }
            case .coverStories:
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.title2.weight(.heavy)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text("\(shelf.items.count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityLabel("\(shelf.items.count) items")
                }
            case .compactDaily:
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            case .modularBento:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
            case .artistFirst:
                HStack(spacing: 10) {
                    Cover(url: shelf.items.first?.thumbnailUrl, pixels: ArtworkSize.row)
                        .frame(width: 34, height: 34)
                        .clipShape(Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                        if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                    }
                }
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(BrowseFont.headline).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(BrowseFont.body).foregroundStyle(.secondary) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, style == .compactDaily ? 4 : 10)
        .padding(.bottom, style == .compactDaily ? 6 : 10)
    }
}

// MARK: - Shelf rows

struct StudioShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StudioShelfHeader(style: style, shelf: shelf, index: index)
            content
        }
        .padding(.bottom, style == .compactDaily ? 14 : BrowseMetrics.shelfBottom)
    }

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .editorialStudio:
            if index.isMultiple(of: 2) {
                SidewaysPages(items: shelf.items, perPage: 5, pageWidth: BrowseMetrics.pageWidth(width), spacing: BrowseMetrics.gutter * 2) { start, page in
                    EditorialList(items: page, start: start + 1, inset: 0, onOpen: onOpen, onMenu: onMenu)
                }
            } else { portraits }
        case .coverStories:
            StoryCarousel(items: shelf.items, shelfTitle: ShelfLocalization.title(shelf.title), width: width, onOpen: onOpen, onMenu: onMenu)
        case .compactDaily:
            SidewaysPages(items: shelf.items, perPage: 4, pageWidth: BrowseMetrics.pageWidth(width), spacing: BrowseMetrics.gutter * 2) { _, page in
                CompactRows(items: page, inset: 0, onOpen: onOpen, onMenu: onMenu)
            }
        case .modularBento:
            SidewaysPages(items: shelf.items, perPage: 4, pageWidth: BrowseMetrics.pageWidth(width), spacing: BrowseMetrics.gutter * 2) { start, page in
                BentoBlock(items: page, mirrored: !index.isMultiple(of: 2), width: BrowseMetrics.pageWidth(width), onOpen: onOpen, onMenu: onMenu)
            }
        case .artistFirst:
            sideways(spacing: 16) { position, item in
                VStack(spacing: 8) {
                    Cover(url: item.thumbnailUrl).frame(width: 120, height: 120).clipShape(Circle())
                    Text(item.creditedArtist).font(.subheadline.weight(.bold)).lineLimit(1)
                    Text(item.title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(width: 128)
            }
        default: // Coverflow's shelves: compact squares.
            sideways(spacing: 10) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    Cover(url: item.thumbnailUrl).frame(width: 112, height: 112)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                    Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(width: 112, alignment: .leading)
            }
        }
    }

    /// Editorial Studio's alternate shelves: portrait one-sheets with serif captions.
    private var portraits: some View {
        sideways(spacing: 14) { _, item in
            VStack(alignment: .leading, spacing: 8) {
                Cover(url: item.thumbnailUrl).frame(width: 132, height: 172)
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                Text(item.title).displayFont(15, weight: .medium).lineLimit(2)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 132, alignment: .leading)
        }
    }

    private func sideways<Card: View>(spacing: CGFloat, @ViewBuilder card: @escaping (Int, ShelfItem) -> Card) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .studioCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

/// Editorial Studio's numbered list: a serif numeral, small square art, the title in serif.
private struct EditorialList: View {
    let items: [ShelfItem]
    let start: Int
    /// The row's side padding: the gutter on the page, nothing inside a sideways page.
    var inset: CGFloat = BrowseMetrics.gutter
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { rank, item in
                HStack(spacing: 14) {
                    Text(String(format: "%02d", start + rank))
                        .displayFont(22, weight: .regular)
                        .foregroundStyle(theme.accentColor)
                        .frame(width: 32, alignment: .leading)
                        .accessibilityHidden(true)
                    Cover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).displayFont(16, weight: .medium).lineLimit(1)
                        Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, inset)
                .overlay(alignment: .bottom) { if rank < items.count - 1 { Hairline().padding(.horizontal, inset - BrowseMetrics.gutter) } }
                .contentShape(Rectangle())
                .studioCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

/// Compact Daily's list rows: 48 pt art and two lines of text, separated by hairlines.
private struct CompactRows: View {
    let items: [ShelfItem]
    var inset: CGFloat = BrowseMetrics.gutter
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                HStack(spacing: 12) {
                    Cover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: item.videoId == nil ? "chevron.right" : "play.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, inset)
                .overlay(alignment: .bottom) {
                    if position < items.count - 1 { Hairline().padding(.horizontal, inset - BrowseMetrics.gutter).padding(.leading, 60) }
                }
                .contentShape(Rectangle())
                .studioCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

/// A sideways run of near-full-screen story cards that page one at a time.
private struct StoryCarousel: View {
    let items: [ShelfItem]
    let shelfTitle: String
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        let cardWidth = width - BrowseMetrics.gutter * 2 - 20
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    StoryCard(item: item, label: "\(shelfTitle) · \(position + 1) / \(items.count)", width: cardWidth, height: cardWidth * 1.15,
                              onOpen: onOpen)
                        .studioCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: items, ahead: 2, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }
}

/// One story: the cover filling the card, its text and a Play or Open button on a scrim at the foot.
private struct StoryCard: View {
    let item: ShelfItem
    let label: String
    let width: CGFloat
    let height: CGFloat
    let onOpen: (ShelfItem) -> Void
    var titleSize: CGFloat = 26

    var body: some View {
        Cover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
            .frame(width: width, height: height)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(label.uppercased()).eyebrowFont(10).tracking(1.2).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                    Text(item.title).font(.system(size: titleSize, weight: .heavy)).foregroundStyle(.white).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.white.opacity(0.85)).lineLimit(1) }
                    Button { onOpen(item) } label: {
                        Label(item.videoId == nil ? "Open" : "Play", systemImage: item.videoId == nil ? "arrow.up.right" : "play.fill")
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(.white, in: Capsule())
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .padding(.top, 60)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Modular Bento's block: one large tile and two stacked squares, then a wide tile; mirrored on
/// alternate shelves so the page does not repeat itself.
private struct BentoBlock: View {
    let items: [ShelfItem]
    let mirrored: Bool
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTokens) private var tokens

    var body: some View {
        let gap: CGFloat = 8
        let small = (width - gap) / 3
        let big = width - gap - small
        VStack(spacing: gap) {
            if let first = items.first {
                HStack(spacing: gap) {
                    if mirrored { stack(Array(items.dropFirst().prefix(2)), side: small, gap: gap) }
                    tile(first, width: big, height: small * 2 + gap, size: 20)
                    if !mirrored { stack(Array(items.dropFirst().prefix(2)), side: small, gap: gap) }
                }
            }
            if items.count > 3 {
                tile(items[3], width: width, height: 104, size: 17, wide: true)
            }
        }
    }

    private func stack(_ items: [ShelfItem], side: CGFloat, gap: CGFloat) -> some View {
        VStack(spacing: gap) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                tile(item, width: side, height: side, size: 13)
            }
        }
    }

    private func tile(_ item: ShelfItem, width: CGFloat, height: CGFloat, size: CGFloat, wide: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: tokens.corner + 4, style: .continuous)
        return Group {
            if wide {
                HStack(spacing: 12) {
                    Cover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: height - 24, height: height - 24)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.system(size: size, weight: .bold)).lineLimit(2)
                        Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(width: width, height: height)
                .background(shape.fill(tokens.cardFill))
            } else {
                Cover(url: item.thumbnailUrl, pixels: width > 200 ? ArtworkSize.header : ArtworkSize.card)
                    .frame(width: width, height: height)
                    .overlay(alignment: .bottomLeading) {
                        Text(item.title).font(.system(size: size, weight: .bold)).foregroundStyle(.white).lineLimit(2)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    }
                    .clipShape(shape)
            }
        }
        .contentShape(shape)
        .studioCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
    }
}

// MARK: - Heroes

/// The first shelf of a Phase 4 layout.
struct StudioHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(\.appearanceTheme) private var theme
    @Environment(\.appearanceTokens) private var tokens
    @State private var centred: Int?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }
    private var items: [ShelfItem] { shelf.items }

    var body: some View {
        Group {
            switch style {
            case .editorialStudio: editorial
            case .coverStories: stories
            case .compactDaily: shortcuts
            case .modularBento: bento
            case .artistFirst: artists
            default: coverflow
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    // A dated front page: dateline, "Today", the lead story, then the rest as a numbered list.
    private var editorial: some View {
        let first = items[0]
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                Text("Today").displayFont(40, weight: .semibold).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            Rectangle().fill(Color.primary.opacity(0.85)).frame(height: 1.5).padding(.horizontal, BrowseMetrics.gutter)
            VStack(alignment: .leading, spacing: 8) {
                Cover(url: first.thumbnailUrl, pixels: ArtworkSize.header)
                    .frame(width: inner, height: inner * 0.62)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                Eyebrow(ShelfLocalization.title(shelf.title), color: theme.accentColor)
                Text(first.title).displayFont(26, weight: .semibold).lineLimit(3)
                let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .contentShape(Rectangle())
            .studioCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            if items.count > 1 {
                Hairline()
                SidewaysPages(items: Array(items.dropFirst()), perPage: 4, pageWidth: BrowseMetrics.pageWidth(width), spacing: BrowseMetrics.gutter * 2) { start, page in
                    EditorialList(items: page, start: start + 1, inset: 0, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
    }

    // One large story, then the rest of the shelf as story cards.
    private var stories: some View {
        let first = items[0]
        let title = ShelfLocalization.title(shelf.title)
        return VStack(alignment: .leading, spacing: 14) {
            StoryCard(item: first, label: "\(title) · 1 / \(items.count)", width: inner, height: inner * 1.3, onOpen: onOpen, titleSize: 32)
                .studioCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                .padding(.horizontal, BrowseMetrics.gutter)
            if items.count > 1 {
                StoryCarousel(items: Array(items.dropFirst()), shelfTitle: title, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    // A 2 × 3 grid of shortcut rows (art at the edge, title beside it), then nothing else: dense.
    private var shortcuts: some View {
        let gap: CGFloat = 8
        let pageWidth = BrowseMetrics.pageWidth(width)
        let column = (pageWidth - gap) / 2
        return VStack(alignment: .leading, spacing: 8) {
            Text(ShelfLocalization.title(shelf.title)).font(.headline).accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrowseMetrics.gutter)
            // Six shortcuts a page, the next page peeking in at the right.
            SidewaysPages(items: items, perPage: 6, pageWidth: pageWidth, spacing: BrowseMetrics.gutter * 2) { _, page in
            LazyVGrid(columns: [GridItem(.fixed(column), spacing: gap), GridItem(.fixed(column), spacing: gap)], spacing: gap) {
                ForEach(Array(page.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 10) {
                        Cover(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 56, height: 56)
                        Text(item.title).font(.caption.weight(.semibold)).lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.trailing, 8)
                    .frame(width: column, height: 56)
                    .background(tokens.cardFill)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .studioCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
            }
        }
    }

    // A wide feature tile, then the bento block for the next four.
    private var bento: some View {
        let first = items[0]
        return VStack(alignment: .leading, spacing: 8) {
            Cover(url: first.thumbnailUrl, pixels: ArtworkSize.header)
                .frame(width: inner, height: inner * 0.62)
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ShelfLocalization.title(shelf.title).uppercased()).eyebrowFont(10).tracking(1.2).foregroundStyle(.white.opacity(0.85))
                        Text(first.title).font(.title2.weight(.bold)).foregroundStyle(.white).lineLimit(2)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .top, endPoint: .bottom))
                }
                .clipShape(RoundedRectangle(cornerRadius: tokens.corner + 6, style: .continuous))
                .studioCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                .padding(.horizontal, BrowseMetrics.gutter)
            if items.count > 1 {
                let pageWidth = BrowseMetrics.pageWidth(width)
                SidewaysPages(items: Array(items.dropFirst()), perPage: 4, pageWidth: pageWidth, spacing: BrowseMetrics.gutter * 2) { start, page in
                    BentoBlock(items: page, mirrored: false, width: pageWidth, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
    }

    // Round portraits with the credited artist under each, the first ringed in the accent.
    private var artists: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ShelfLocalization.title(shelf.title)).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrowseMetrics.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                        VStack(spacing: 8) {
                            Cover(url: item.thumbnailUrl).frame(width: 96, height: 96).clipShape(Circle())
                                .padding(3)
                                .overlay(Circle().strokeBorder(position == 0 ? theme.accentColor : .clear, lineWidth: 2))
                            Text(item.creditedArtist).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(item.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: 104)
                        .studioCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .scrollClipDisabled()
        }
    }

    // The cover stage: the centred cover flat and large, its neighbours turned away. The turn follows
    // the scroll position only, so nothing redraws while the stage is at rest.
    private var coverflow: some View {
        let side = min(inner * 0.72, 300)
        let current = items.indices.contains(centred ?? 0) ? items[centred ?? 0] : items[0]
        return VStack(spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: -side * 0.18) {
                    ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                        Cover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
                            .frame(width: side, height: side)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .shadow(color: .black.opacity(0.35), radius: 14, y: 10)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .rotation3DEffect(.degrees(phase.value * -48), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                                    .scaleEffect(1 - abs(phase.value) * 0.2)
                                    .opacity(1 - abs(phase.value) * 0.35)
                            }
                            .zIndex(position == (centred ?? 0) ? 1 : 0)
                            .studioCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                            .id(position)
                            .prefetchingCovers(after: position, in: items, ahead: 3, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (width - side) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $centred)
            .frame(height: side + 24)
            VStack(spacing: 3) {
                Text(current.title).font(.headline).lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(current.subtitle)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .accessibilityHidden(true)
        }
    }
}
