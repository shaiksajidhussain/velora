import BitChordCore
import SwiftUI
import Theming

// The Home layouts (HomeStyle). Each draws the same feed HomeScreen loads: the same shelves, in the
// same order, with the same open and menu actions. This file draws the four kept from Phase 3
// (Signature, Native Elegance, Cinematic, Mosaic Flow); HomeLayoutsStudio.swift the six of Phase 4; HomeLayoutsObjects.swift the six object layouts.

extension HomeStyle {
    /// Whether the layout draws in its own designed colours: only with Layout colours on, and only
    /// for the layouts designed in a fixed scheme. Otherwise it follows the app theme.
    @MainActor var ownsColors: Bool { isTerminal || (AppearanceStore.shared.layoutColors && designScheme != nil) }

    /// The scheme the layout pins on its screen, or nil to keep the theme's.
    @MainActor var scheme: ColorScheme? {
        if let terminalLook { return TerminalKit.current(terminalLook).scheme }
        return ownsColors ? designScheme : nil
    }

    @MainActor var followsTheme: Bool { !ownsColors }

    /// The layout's colour in a theme: the theme's accent unless the layout owns its colours.
    @MainActor func accent(in theme: AppearanceTheme) -> Color { ownsColors ? designAccent : theme.accentColor }

    /// The layout's colour: the theme's accent, or the designed one with Layout colours on.
    @MainActor var accent: Color { accent(in: AppearanceStore.shared.resolvedTheme) }

    /// The layout's designed signature colour (used only with Layout colours on).
    var designAccent: Color {
        if isTerminal { return terminalAccent }
        return switch self {
        case .cinematic: RGB(hex: 0xFFD6A0).color
        case .mosaicFlow: RGB(hex: 0x4F7BFF).color
        case .neonNight: RGB(hex: 0xFF2BD6).color
        default: .accentColor
        }
    }

    /// The layout's canvas: the theme's, or the designed one with Layout colours on.
    @MainActor var canvas: Color {
        let theme = AppearanceStore.shared.resolvedTheme
        guard ownsColors else { return theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor }
        return designCanvas
    }

    var designCanvas: Color {
        if isTerminal { return terminalCanvas }
        return switch self {
        case .cinematic: RGB(hex: 0x07070A).color
        case .mosaicFlow: RGB(hex: 0x050505).color
        case .neonNight: RGB(hex: 0x05030A).color
        default: .clear
        }
    }
}

extension HomeStyle {
    /// A terminal layout's colours, following Terminal Studio. (Read on the main actor, where views are.)
    var terminalAccent: Color { MainActor.assumeIsolated { TerminalKit.current(terminalLook ?? .matrix).accent } }
    var terminalCanvas: Color { MainActor.assumeIsolated { TerminalKit.current(terminalLook ?? .matrix).screen } }
}

// MARK: - Backdrop

/// The canvas behind a Home layout. Artwork-lit layouts read the hero's palette.
struct HomeStyleBackdrop: View {
    let style: HomeStyle
    let heroArt: String?
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.globalBackgroundActive) private var global

    var body: some View {
        ZStack {
            // Over a global background a theme-following layout keeps the background showing.
            global && style.followsTheme ? Color.clear : style.canvas
            // Light themes take the artwork light at a lower strength, so dark text stays legible.
            Group {
                switch style {
                case .cinematic:
                    ArtworkPaletteReader(artwork: heroArt) { palette in
                        LinearGradient(colors: [RGB(palette.background).scaled(0.9).color, style.canvas], startPoint: .top, endPoint: .center)
                    }
                case .signature:
                    RadialGradient(colors: [style.accent(in: theme).opacity(colorScheme == .dark ? 0.42 : 0.5), .clear],
                                   center: UnitPoint(x: 0.5, y: 0.02), startRadius: 0, endRadius: 460)
                case .neonNight:
                    RadialGradient(colors: [style.accent(in: theme).opacity(colorScheme == .dark ? 0.28 : 0.2), .clear],
                                   center: UnitPoint(x: 0.85, y: 0), startRadius: 0, endRadius: 420)
                default:
                    // The other layouts draw on the theme's canvas (or the global background) alone.
                    EmptyView()
                }
            }
            .opacity(style.followsTheme && colorScheme == .light ? 0.45 : 1)
            // The glow runs up under the top bar, as a global background does, so the bar and the
            // page are one surface; stopping at the bar's edge drew a hard line under the title.
            // It is a translucent wash of the accent, so the bar keeps the theme's light or dark.
            .ignoresSafeArea()
            // The concept layouts' light, at its own strength (it sets its opacity itself).
            if style.isConcept {
                ConceptBackdrop(style: style)
                    .opacity(colorScheme == .light && style != .softPress ? 0.5 : 1)
                    .ignoresSafeArea()
            }
        }
        // Following the theme, not under the top bar: a page layer drawn beneath the Liquid Glass
        // bar makes it take the window's style rather than the theme's (ThemeWiringTests); the theme
        // canvas fills that strip. A layout that owns its colours pins its scheme, bar included.
        .ignoresSafeArea(edges: style.followsTheme ? [.horizontal, .bottom] : .all)
        .accessibilityHidden(true)
    }
}

// MARK: - Headers

/// A shelf heading in the layout's voice.
struct StyledShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int

    var body: some View {
        switch style {
        case _ where style.line != nil:
            LineShelfHeader(line: style.line ?? .dot, shelf: shelf)
        case _ where style.isTerminal:
            TerminalShelfHeader(style: style, shelf: shelf)
        case _ where style.isConcept:
            ConceptShelfHeader(style: style, shelf: shelf)
        case _ where style.isStudio:
            StudioShelfHeader(style: style, shelf: shelf, index: index)
        case _ where style.isObject:
            ObjectShelfHeader(style: style, shelf: shelf, index: index)
        case _ where style.isPremium:
            PremiumShelfHeader(style: style, shelf: shelf, index: index)
        case _ where style.isStreaming:
            StreamingShelfHeader(style: style, shelf: shelf, index: index)
        case _ where style.isAesthetic:
            AestheticShelfHeader(style: style, shelf: shelf, index: index)
        default:
            BrowseSectionHeader(title: shelf.title, subtitle: shelf.subtitle)
        }
    }
}

// MARK: - Tiles

/// Artwork with an optional caption laid over it, in any shape the layout wants.
struct ArtTile<S: Shape>: View {
    let item: ShelfItem
    let width: CGFloat
    let height: CGFloat
    let shape: S
    var pixels: Int = ArtworkSize.card
    var overlayCaption = false
    var titleFont: Font = BrowseFont.title

    var body: some View {
        Color.clear
            .frame(width: width, height: height)
            .overlay { ArtworkImage(item.thumbnailUrl, pixels: pixels, cornerRadius: 0) }
            .overlay(alignment: .bottomLeading) {
                if overlayCaption {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(titleFont).foregroundStyle(.white).lineLimit(2)
                        let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                        if !sub.isEmpty {
                            Text(sub).font(BrowseFont.body).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .padding(.top, 24)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                }
            }
            .clipShape(shape)
            .contentShape(shape)
    }
}

/// Title and subtitle under a tile.
struct TileCaption: View {
    let item: ShelfItem
    var serif = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Group {
                if serif { Text(item.title).displayFont(16, weight: .medium) } else { Text(item.title).font(BrowseFont.title) }
            }
            .lineLimit(1)
            Text(ShelfLocalization.cardSubtitle(item.subtitle))
                .font(BrowseFont.body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/// One card of a shelf, in the layout's shape.
struct StyledShelfCard: View {
    let style: HomeStyle
    let item: ShelfItem
    /// Position in the shelf (Mosaic Flow alternates sizes).
    let position: Int

    var body: some View {
        card
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("shelfCard")
    }

    @ViewBuilder
    private var card: some View {
        let w = BrowseMetrics.shelfCardWidth
        switch style {
        case .cinematic:
            ArtTile(item: item, width: 248, height: 148, shape: RoundedRectangle(cornerRadius: 14, style: .continuous),
                    pixels: ArtworkSize.header, overlayCaption: true)
        case .nativeElegance:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w, shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 5)
                TileCaption(item: item)
            }
            .frame(width: w, alignment: .leading)
        case .signature:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w,
                        shape: UnevenRoundedRectangle(topLeadingRadius: w / 2, bottomLeadingRadius: 14, bottomTrailingRadius: 14, topTrailingRadius: w / 2, style: .continuous))
                TileCaption(item: item)
            }
            .frame(width: w, alignment: .leading)
        case .mosaicFlow:
            let tall = position % 3 == 0
            ArtTile(item: item, width: tall ? 168 : 132, height: tall ? 210 : 132, shape: RoundedRectangle(cornerRadius: 6, style: .continuous),
                    overlayCaption: true, titleFont: BrowseFont.titleSmall)
        default:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w, shape: RoundedRectangle(cornerRadius: 12, style: .continuous))
                TileCaption(item: item)
            }
            .frame(width: w, alignment: .leading)
        }
    }
}

// MARK: - Shelf rows

/// A shelf after the hero, in the layout's form.
struct StyledShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    /// The page's width (the Phase 4 layouts size their tiles from it).
    var width: CGFloat = 393
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        if let line = style.line {
            LineShelfRow(line: line, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isTerminal {
            TerminalShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isConcept {
            ConceptShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isDailyFeed {
            DailyFeedShelfRow(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isStudio {
            StudioShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isObject {
            ObjectShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isPremium {
            PremiumShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isStreaming {
            StreamingShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isAesthetic {
            AestheticShelfRow(style: style, shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
        } else {
            standardRow
        }
    }

    private var standardRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            StyledShelfHeader(style: style, shelf: shelf, index: index)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: style == .mosaicFlow ? .bottom : .top, spacing: style == .mosaicFlow ? 4 : BrowseMetrics.cardSpacing) {
                    ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                        StyledShelfCard(style: style, item: item, position: position)
                            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
                            .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, style == .mosaicFlow ? 4 : BrowseMetrics.gutter)
            }
            .scrollClipDisabled()
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }
}

// MARK: - Heroes

/// The first shelf, as the layout's hero.
struct StyledHomeHero: View {
    @Environment(\.appearanceTheme) private var theme
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        if style == .nativeElegance || shelf.items.isEmpty {
            HeroShelf(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if let line = style.line {
            LineHomeHero(line: line, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isTerminal {
            TerminalHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isConcept {
            ConceptHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style == .signature {
            signatureHero
        } else if style.isDailyFeed {
            DailyFeedHero(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isStudio {
            StudioHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isObject {
            ObjectHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isPremium {
            PremiumHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isStreaming {
            StreamingHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else if style.isAesthetic {
            AestheticHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                hero
                let rest = Array(shelf.items.dropFirst(heroCount))
                if !rest.isEmpty {
                    StyledShelfRow(style: style, shelf: HomeShelf(title: shelf.title, items: rest, subtitle: shelf.subtitle), index: 0, width: width,
                                   onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.bottom, 4)
        }
    }

    /// Signature: the original hero row's size, each card an arch lit by the theme's glow.
    private var signatureHero: some View {
        let cardWidth = BrowseMetrics.heroCardWidth(width)
        let height = cardWidth / BrowseMetrics.heroCardRatio
        return VStack(alignment: .leading, spacing: 0) {
            BrowseSectionHeader(title: shelf.title, subtitle: shelf.subtitle)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: BrowseMetrics.cardSpacing) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                        tile(item, cardWidth, height,
                             UnevenRoundedRectangle(topLeadingRadius: cardWidth / 2, bottomLeadingRadius: 18, bottomTrailingRadius: 18,
                                                    topTrailingRadius: cardWidth / 2, style: .continuous))
                            .shadow(color: theme.accentColor.opacity(0.35), radius: 18, y: 8)
                            .prefetchingCovers(after: index, in: items, ahead: 2, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
                .padding(.vertical, 4)
            }
            .scrollClipDisabled()
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private var heroCount: Int {
        switch style {
        case .mosaicFlow: 5
        default: 1
        }
    }

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }
    private var items: [ShelfItem] { shelf.items }

    private func tile<S: Shape>(_ item: ShelfItem, _ w: CGFloat, _ h: CGFloat, _ shape: S, caption: Bool = true, font: Font = BrowseFont.titleLarge) -> some View {
        ArtTile(item: item, width: w, height: h, shape: shape, pixels: ArtworkSize.header, overlayCaption: caption, titleFont: font)
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("heroCard")
    }

    @ViewBuilder
    private var hero: some View {
        let first = items[0]
        switch style {
        case .cinematic:
            tile(first, width, width * 1.1, Rectangle(), font: .system(size: 34, weight: .heavy))
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        case .signature:
            VStack(spacing: 12) {
                tile(first, inner * 0.82, inner * 0.98,
                     UnevenRoundedRectangle(topLeadingRadius: inner * 0.41, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: inner * 0.41, style: .continuous))
                    .shadow(color: style.accent.opacity(0.5), radius: 30, y: 10)
            }
            .frame(maxWidth: .infinity)
        case .mosaicFlow:
            let unit = (width - 8) / 3
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    tile(first, unit * 2 + 4, unit * 2 + 4, Rectangle())
                    VStack(spacing: 4) {
                        ForEach(Array(items.dropFirst().prefix(2).enumerated()), id: \.offset) { _, item in
                            tile(item, unit, unit, Rectangle(), font: BrowseFont.titleSmall)
                        }
                    }
                }
                HStack(spacing: 4) {
                    ForEach(Array(items.dropFirst(3).prefix(2).enumerated()), id: \.offset) { _, item in
                        tile(item, (width - 4) / 2, unit, Rectangle(), font: BrowseFont.titleSmall)
                    }
                }
            }
            .frame(width: width)
        default:
            EmptyView()
        }
    }
}

