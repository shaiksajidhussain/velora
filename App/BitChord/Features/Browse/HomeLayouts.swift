import BitChordCore
import SwiftUI
import Theming

// The eight Home layouts (HomeStyle). Each draws the same feed HomeScreen loads: the same shelves,
// in the same order, with the same open and menu actions; only the presentation differs.

extension HomeStyle {
    /// Whether the layout draws in its own designed colours: only with Layout colours on, and only
    /// for the layouts designed in a fixed scheme. Otherwise it follows the app theme.
    @MainActor var ownsColors: Bool { AppearanceStore.shared.layoutColors && designScheme != nil }

    /// The scheme the layout pins on its screen, or nil to keep the theme's.
    @MainActor var scheme: ColorScheme? { ownsColors ? designScheme : nil }

    @MainActor var followsTheme: Bool { !ownsColors }

    /// The layout's colour in a theme: the theme's accent unless the layout owns its colours.
    @MainActor func accent(in theme: AppearanceTheme) -> Color { ownsColors ? designAccent : theme.accentColor }

    /// The layout's colour: the theme's accent, or the designed one with Layout colours on.
    @MainActor var accent: Color { accent(in: AppearanceStore.shared.resolvedTheme) }

    /// The layout's designed signature colour.
    var designAccent: Color {
        switch self {
        case .modernLuxury: RGB(hex: 0xC9C9D1).color
        case .cinematic: RGB(hex: 0xFFD6A0).color
        case .nativeElegance: .accentColor
        case .futureGlass: RGB(hex: 0xA78BFA).color
        case .editorialBento: RGB(hex: 0xC2410C).color
        case .signature: RGB(hex: 0xFFB547).color
        case .auroraGlass: RGB(hex: 0x8FD3FF).color
        case .mosaicFlow: RGB(hex: 0x4F7BFF).color
        case .pureLiquid: RGB(hex: 0x9ED8FF).color
        case .auroraFlow: RGB(hex: 0x6EE7B7).color
        case .livingCinema: RGB(hex: 0xF5C46B).color
        case .liquidChrome: RGB(hex: 0xB8C7DA).color
        case .nebulaGlass: RGB(hex: 0xF472B6).color
        case .liquidEmerald: RGB(hex: 0x2DD4BF).color
        case .spatialGlass: RGB(hex: 0x5E5CE6).color
        case .crimsonEclipse: RGB(hex: 0xE11D2E).color
        }
    }

    /// The layout's canvas: the theme's, or the designed one with Layout colours on.
    @MainActor var canvas: Color {
        let theme = AppearanceStore.shared.resolvedTheme
        guard ownsColors else { return theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor }
        return designCanvas
    }

    var designCanvas: Color {
        switch self {
        case .modernLuxury: .black
        case .cinematic: RGB(hex: 0x07070A).color
        case .nativeElegance: .clear
        case .futureGlass: RGB(hex: 0x0B0620).color
        case .editorialBento: RGB(hex: 0xF4F1EA).color
        case .signature: RGB(hex: 0x0E0A06).color
        case .auroraGlass: RGB(hex: 0x050814).color
        case .mosaicFlow: RGB(hex: 0x050505).color
        case .pureLiquid: RGB(hex: 0x080B10).color
        case .auroraFlow: RGB(hex: 0x060914).color
        case .livingCinema: RGB(hex: 0x0C0906).color
        case .liquidChrome: RGB(hex: 0x131518).color
        case .nebulaGlass: RGB(hex: 0x0A0616).color
        case .liquidEmerald: RGB(hex: 0x021713).color
        case .spatialGlass: RGB(hex: 0xE8EBF2).color
        case .crimsonEclipse: RGB(hex: 0x050304).color
        }
    }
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
                case .futureGlass:
                    RadialGradient(colors: [RGB(hex: 0x5B21B6).color.opacity(0.55), .clear], center: .topTrailing, startRadius: 0, endRadius: 520)
                    RadialGradient(colors: [RGB(hex: 0x1D4ED8).color.opacity(0.35), .clear], center: .bottomLeading, startRadius: 0, endRadius: 480)
                case .signature:
                    RadialGradient(colors: [style.accent(in: theme).opacity(colorScheme == .dark ? 0.42 : 0.5), .clear],
                                   center: UnitPoint(x: 0.5, y: 0.02), startRadius: 0, endRadius: 460)
                case .auroraGlass:
                    ArtworkPaletteReader(artwork: heroArt) { palette in
                        LivingAurora(colors: [RGB(palette.accent).color, style.accent, RGB(palette.wash).color, RGB(hex: 0x7C3AED).color],
                                     base: style.canvas, energy: 0.7)
                            .opacity(0.85)
                    }
                case .modernLuxury, .nativeElegance, .editorialBento, .mosaicFlow:
                    EmptyView()
                default:
                    // The experience layouts: their own canvas light, unless a background is moving behind.
                    if !(global && style.followsTheme) { ExperienceHomeBackdrop(style: style, heroArt: heroArt) }
                }
            }
            .opacity(style.followsTheme && colorScheme == .light ? 0.45 : 1)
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
        case .modernLuxury:
            VStack(alignment: .leading, spacing: 6) {
                Rectangle().fill(style.accent.opacity(0.35)).frame(height: 0.5)
                    .padding(.bottom, 8)
                if !shelf.subtitle.isEmpty { Eyebrow(ShelfLocalization.subtitle(shelf.subtitle), color: style.accent) }
                Text(ShelfLocalization.title(shelf.title))
                    .displayFont(24, weight: .light)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.vertical, 10)
        case .editorialBento:
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(String(format: "%02d", index + 1))
                    .scaledFont(13, weight: .bold, design: .monospaced)
                    .foregroundStyle(style.accent)
                    .accessibilityHidden(true)
                Text(ShelfLocalization.title(shelf.title))
                    .displayFont(24, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.vertical, 10)
        case .futureGlass, .auroraGlass:
            VStack(alignment: .leading, spacing: 2) {
                if !shelf.subtitle.isEmpty { Eyebrow(ShelfLocalization.subtitle(shelf.subtitle), color: style.accent) }
                Text(ShelfLocalization.title(shelf.title))
                    .font(BrowseFont.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.vertical, 10)
        case _ where style.isExperience:
            ExperienceShelfHeader(style: style, shelf: shelf)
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
        case .modernLuxury:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w, shape: Rectangle())
                    .overlay(Rectangle().strokeBorder(style.accent.opacity(0.3), lineWidth: 0.5))
                TileCaption(item: item, serif: true)
            }
            .frame(width: w, alignment: .leading)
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
        case .futureGlass:
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w - 12, height: w - 12, shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                TileCaption(item: item)
            }
            .padding(6)
            .frame(width: w, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: style.accent.opacity(0.12))
            .shadow(color: style.accent.opacity(0.25), radius: 14)
        case .editorialBento:
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w, height: w * 1.2, shape: RoundedRectangle(cornerRadius: 4, style: .continuous))
                TileCaption(item: item, serif: true)
            }
            .frame(width: w, alignment: .leading)
        case .signature:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w,
                        shape: UnevenRoundedRectangle(topLeadingRadius: w / 2, bottomLeadingRadius: 14, bottomTrailingRadius: 14, topTrailingRadius: w / 2, style: .continuous))
                TileCaption(item: item)
            }
            .frame(width: w, alignment: .leading)
        case .auroraGlass:
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w - 16, height: w - 16, shape: RoundedRectangle(cornerRadius: 14, style: .continuous))
                TileCaption(item: item)
            }
            .padding(8)
            .frame(width: w, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        case .mosaicFlow:
            let tall = position % 3 == 0
            ArtTile(item: item, width: tall ? 168 : 132, height: tall ? 210 : 132, shape: RoundedRectangle(cornerRadius: 6, style: .continuous),
                    overlayCaption: true, titleFont: BrowseFont.titleSmall)
        default:
            ExperienceShelfCard(style: style, item: item, position: position)
        }
    }
}

// MARK: - Shelf rows

/// A shelf after the hero, in the layout's form.
struct StyledShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StyledShelfHeader(style: style, shelf: shelf, index: index)
            if style == .editorialBento && index % 2 == 1 {
                numberedList
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: style == .mosaicFlow ? .bottom : .top, spacing: style == .mosaicFlow ? 4 : BrowseMetrics.cardSpacing) {
                        ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                            StyledShelfCard(style: style, item: item, position: position)
                                .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
                                .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                        }
                    }
                    .padding(.horizontal, style == .mosaicFlow ? 4 : BrowseMetrics.gutter)
                    .padding(.vertical, style == .futureGlass ? 10 : 0)
                }
                .scrollClipDisabled()
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Editorial Bento's numbered stories: the shelf as a ranked list (first five).
    private var numberedList: some View {
        VStack(spacing: 0) {
            ForEach(Array(shelf.items.prefix(5).enumerated()), id: \.offset) { rank, item in
                HStack(spacing: 14) {
                    Text("\(rank + 1)")
                        .displayFont(30, weight: .bold)
                        .foregroundStyle(style.accent)
                        .frame(width: 34)
                        .accessibilityHidden(true)
                    CroppedArtwork(raw: item.thumbnailUrl, pixels: ArtworkSize.row, width: 54, cornerRadius: 4)
                    TileCaption(item: item, serif: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, BrowseMetrics.gutter)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5).padding(.leading, BrowseMetrics.gutter + 48) }
                .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("shelfCard")
            }
        }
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
        } else if style == .signature {
            signatureHero
        } else if style.isExperience {
            ExperienceHomeHero(style: style, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                hero
                let rest = Array(shelf.items.dropFirst(heroCount))
                if !rest.isEmpty {
                    StyledShelfRow(style: style, shelf: HomeShelf(title: shelf.title, items: rest, subtitle: shelf.subtitle), index: 0,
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
        case .editorialBento: 3
        case .auroraGlass: 6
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
        case .modernLuxury:
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow("Featured", color: style.accent)
                tile(first, inner, inner * 1.05, Rectangle(), caption: false)
                    .overlay(Rectangle().strokeBorder(style.accent.opacity(0.35), lineWidth: 0.5))
                Text(first.title).displayFont(30, weight: .light).lineLimit(2)
                Text(ShelfLocalization.cardSubtitle(first.subtitle)).font(BrowseFont.body).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        case .cinematic:
            tile(first, width, width * 1.1, Rectangle(), font: .system(size: 34, weight: .heavy))
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        case .futureGlass:
            tile(first, inner - 16, (inner - 16) * 0.75, RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(8)
                .glassSurface(in: RoundedRectangle(cornerRadius: 28, style: .continuous), tint: style.accent.opacity(0.15))
                .shadow(color: style.accent.opacity(0.45), radius: 24)
                .padding(.horizontal, BrowseMetrics.gutter)
        case .editorialBento:
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(ShelfLocalization.title(shelf.title), color: style.accent)
                Text(first.title).displayFont(36, weight: .bold).lineLimit(3)
                let big = (inner - 8) * 0.62, small = inner - 8 - big
                HStack(alignment: .top, spacing: 8) {
                    tile(first, big, big * 1.25, RoundedRectangle(cornerRadius: 6, style: .continuous), caption: false)
                    VStack(spacing: 8) {
                        ForEach(Array(items.dropFirst().prefix(2).enumerated()), id: \.offset) { _, item in
                            tile(item, small, (big * 1.25 - 8) / 2, RoundedRectangle(cornerRadius: 6, style: .continuous), font: BrowseFont.titleSmall)
                        }
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        case .signature:
            VStack(spacing: 12) {
                tile(first, inner * 0.82, inner * 0.98,
                     UnevenRoundedRectangle(topLeadingRadius: inner * 0.41, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: inner * 0.41, style: .continuous))
                    .shadow(color: style.accent.opacity(0.5), radius: 30, y: 10)
            }
            .frame(maxWidth: .infinity)
        case .auroraGlass:
            let col = (inner - 10) / 2
            HStack(alignment: .top, spacing: 10) {
                ForEach(0..<2, id: \.self) { column in
                    VStack(spacing: 10) {
                        ForEach(Array(items.prefix(6).enumerated()).filter { $0.offset % 2 == column }, id: \.offset) { pair in
                            let h = col * ([1.3, 0.9, 1.1][(pair.offset / 2 + column) % 3])
                            tile(pair.element, col, h, RoundedRectangle(cornerRadius: 20, style: .continuous), font: BrowseFont.titleSmall)
                        }
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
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

// MARK: - Live switcher

/// A compact control that switches the Home layout in place.
struct HomeLayoutSwitcher: View {
    @Bindable var appearance: AppearanceStore
    /// Icon only, for a toolbar (which draws its own glass).
    var compact = false

    var body: some View {
        Menu {
            Picker("Home layout", selection: $appearance.homeStyle.animation(Motion.expand)) {
                ForEach(HomeStyle.allCases) { style in
                    Label(style.title, systemImage: style.symbol).tag(style)
                }
            }
        } label: {
            if compact {
                Image(systemName: appearance.homeStyle.symbol)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: appearance.homeStyle.symbol)
                    Text(appearance.homeStyle.title)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }
                .font(BrowseFont.titleSmall)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassSurface(interactive: true)
            }
        }
        .accessibilityLabel("Home layout, \(appearance.homeStyle.title)")
        .accessibilityIdentifier("home.layoutSwitcher")
    }
}
