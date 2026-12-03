import BitChordCore
import SwiftUI
import Theming

// The eight Phase 3 Home layouts (Pure Liquid … Crimson Eclipse). Like the first eight they draw the
// same feed HomeScreen loads, with the same open and menu actions; each has its own hero, card,
// heading and canvas. All motion here (reflections, drifting posters, tides, coronas) is generated
// from the clock and held still by Reduce Motion, Motion off and Low Power Mode.

extension HomeStyle {
    /// The Phase 3 experience layouts, drawn by this file.
    var isExperience: Bool {
        switch self {
        case .pureLiquid, .auroraFlow, .livingCinema, .liquidChrome, .nebulaGlass, .liquidEmerald, .spatialGlass, .crimsonEclipse: true
        default: false
        }
    }

    /// Whether a card or hero of the layout moves by itself (labelled in the gallery).
    var hasGeneratedMotion: Bool { isExperience || self == .auroraGlass }
}

// MARK: - Clock

/// The clock for a layout's own motion: seconds, or a fixed moment when motion is held.
struct LayoutClock<Content: View>: View {
    var interval: Double = 1.0 / 30
    @ViewBuilder let content: (Double) -> Content

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let animate = motion != .off && scenePhase == .active && !PowerState.shared.lowPower
        TimelineView(.animation(minimumInterval: interval, paused: !animate)) { context in
            content(animate ? context.date.timeIntervalSinceReferenceDate * max(motion.amount, 0.5) : 0)
        }
    }
}

/// A shape whose bottom edge is a wave, for Liquid Emerald's tide line.
struct TideShape: Shape {
    var phase: Double
    var amplitude: CGFloat = 8
    var depth: CGFloat = 0.82

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: rect.maxX, y: 0))
        let base = rect.height * depth
        p.addLine(to: CGPoint(x: rect.maxX, y: base))
        for x in stride(from: rect.maxX, through: 0, by: -4) {
            p.addLine(to: CGPoint(x: x, y: base + sin(x / rect.width * 2 * .pi * 1.5 + phase) * amplitude))
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Backdrops

/// What an experience layout draws over the canvas when no moving background is on (with one, the
/// background is the backdrop).
struct ExperienceHomeBackdrop: View {
    let style: HomeStyle
    let heroArt: String?
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let accent = style.accent(in: theme)
        switch style {
        case .pureLiquid:
            RadialGradient(colors: [accent.opacity(0.28), .clear], center: UnitPoint(x: 0.85, y: 0), startRadius: 0, endRadius: 520)
        case .auroraFlow:
            LayoutClock { t in
                AuroraFrame(t: t * 0.1, colors: [accent, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color, RGB(hex: 0x22D3A6).color])
            }
            .opacity(0.7)
        case .livingCinema:
            ArtworkPaletteReader(artwork: heroArt) { palette in
                LinearGradient(colors: [RGB(palette.background).scaled(0.8).color.opacity(0.9), .clear], startPoint: .top, endPoint: .center)
            }
        case .liquidChrome:
            LinearGradient(colors: [Color.white.opacity(0.1), .clear, Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .nebulaGlass:
            ZStack {
                RadialGradient(colors: [accent.opacity(0.35), .clear], center: .topTrailing, startRadius: 0, endRadius: 460)
                RadialGradient(colors: [RGB(hex: 0x6D28D9).color.opacity(0.4), .clear], center: .bottomLeading, startRadius: 0, endRadius: 520)
            }
        case .liquidEmerald:
            RadialGradient(colors: [accent.opacity(0.3), .clear], center: .bottom, startRadius: 0, endRadius: 560)
        case .spatialGlass:
            ZStack {
                RadialGradient(colors: [RGB(hex: 0xC4B5FD).color.opacity(0.45), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
                RadialGradient(colors: [RGB(hex: 0xF9A8D4).color.opacity(0.35), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 460)
            }
        case .crimsonEclipse:
            RadialGradient(colors: [accent.opacity(0.35), .clear], center: UnitPoint(x: 0.5, y: -0.05), startRadius: 0, endRadius: 380)
        default:
            EmptyView()
        }
    }
}

// MARK: - Headings

struct ExperienceShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let accent = style.accent(in: theme)
        let title = ShelfLocalization.title(shelf.title)
        let subtitle = shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle)
        Group {
            switch style {
            case .pureLiquid:
                VStack(alignment: .leading, spacing: 6) {
                    if let subtitle {
                        Text(subtitle).font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                            .glassSurface(in: Capsule())
                    }
                    Text(title).font(.system(size: 24, weight: .light)).accessibilityAddTraits(.isHeader)
                }
            case .auroraFlow:
                VStack(alignment: .leading, spacing: 2) {
                    if let subtitle { Text(subtitle).font(.caption.weight(.medium)).foregroundStyle(.secondary) }
                    Text(title).font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [accent, RGB(hex: 0x8B5CF6).color, RGB(hex: 0x38BDF8).color], startPoint: .leading, endPoint: .trailing))
                        .accessibilityAddTraits(.isHeader)
                }
            case .livingCinema:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.uppercased()).font(.system(size: 26, weight: .black).width(.condensed)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(accent) }
                }
            case .liquidChrome:
                VStack(alignment: .leading, spacing: 6) {
                    Capsule().fill(LinearGradient(colors: [Color(white: 0.95), Color(white: 0.4), Color(white: 0.85)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 44, height: 2)
                    Text(title.uppercased()).font(.system(size: 15, weight: .semibold, design: .monospaced)).tracking(2.5)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption2.monospaced()).foregroundStyle(.secondary) }
                }
            case .nebulaGlass:
                HStack(spacing: 8) {
                    Image(systemName: "sparkle").foregroundStyle(accent).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.system(size: 22, weight: .semibold, design: .rounded)).accessibilityAddTraits(.isHeader)
                        if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            case .liquidEmerald:
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "water.waves").font(.footnote.weight(.bold)).foregroundStyle(accent).accessibilityHidden(true)
                    Text(title).font(.system(size: 23, weight: .medium, design: .serif)).accessibilityAddTraits(.isHeader)
                }
            case .spatialGlass:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 24, weight: .semibold, design: .rounded)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.footnote).foregroundStyle(.secondary) }
                }
            case .crimsonEclipse:
                HStack(spacing: 10) {
                    Rectangle().fill(accent).frame(width: 3, height: 24)
                    Text(title.uppercased()).font(.system(size: 20, weight: .heavy)).tracking(1.2).accessibilityAddTraits(.isHeader)
                }
            default:
                Text(title)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.vertical, 10)
    }
}

// MARK: - Cards

struct ExperienceShelfCard: View {
    let style: HomeStyle
    let item: ShelfItem
    let position: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let w = BrowseMetrics.shelfCardWidth
        let accent = style.accent(in: theme)
        switch style {
        case .pureLiquid:
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w - 12, height: w - 12, shape: RoundedRectangle(cornerRadius: 17, style: .continuous))
                TileCaption(item: item).padding(.horizontal, 4).padding(.bottom, 4)
            }
            .padding(6)
            .frame(width: w, alignment: .leading)
            .glassSurface(in: shape)
            .liquidSheen(in: shape, strength: 0.8, phase: Double(position) * 0.13)
        case .auroraFlow:
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w, shape: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .shadow(color: accent.opacity(0.45), radius: 16, y: 6)
                TileCaption(item: item)
            }
            .frame(width: w, alignment: .leading)
        case .livingCinema:
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: 124, height: 186, shape: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
                Text(item.title).font(.system(size: 14, weight: .bold).width(.condensed)).lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(BrowseFont.body).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 124, alignment: .leading)
        case .liquidChrome:
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            VStack(alignment: .leading, spacing: 10) {
                ArtTile(item: item, width: w, height: w, shape: shape)
                    .chromeRim(in: shape, width: 1.6)
                Text(item.title.uppercased()).font(.system(size: 12, weight: .semibold, design: .monospaced)).tracking(1).lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption2.monospaced()).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: w, alignment: .leading)
        case .nebulaGlass:
            VStack(spacing: 10) {
                ArtTile(item: item, width: w - 14, height: w - 14, shape: Circle())
                    .padding(7)
                    .glassSurface(in: Circle(), tint: accent.opacity(0.15))
                    .shadow(color: accent.opacity(0.4), radius: 14)
                TileCaption(item: item).multilineTextAlignment(.center)
            }
            .frame(width: w)
        case .liquidEmerald:
            VStack(alignment: .leading, spacing: 4) {
                ArtTile(item: item, width: w, height: w * 1.08, shape: TideShape(phase: Double(position) * 1.1, amplitude: 6, depth: 0.9))
                TileCaption(item: item, serif: true)
            }
            .frame(width: w, alignment: .leading)
        case .spatialGlass:
            let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w - 12, height: w - 12, shape: RoundedRectangle(cornerRadius: 18, style: .continuous))
                TileCaption(item: item).padding(.horizontal, 4).padding(.bottom, 6)
            }
            .padding(6)
            .frame(width: w, alignment: .leading)
            .glassSurface(in: shape)
            .shadow(color: .black.opacity(0.14), radius: 16, y: 10)
            // Panes turn toward the centre of the row as they scroll, like windows placed in space.
            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content
                    .rotation3DEffect(.degrees(phase.value * -22), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .scaleEffect(1 - abs(phase.value) * 0.06)
            }
        case .crimsonEclipse:
            VStack(alignment: .leading, spacing: 8) {
                ArtTile(item: item, width: w, height: w, shape: Rectangle())
                    .overlay(alignment: .bottom) { Rectangle().fill(accent).frame(height: 3) }
                Text(item.title).font(.system(size: 14, weight: .heavy)).lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(BrowseFont.body).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: w, alignment: .leading)
        default:
            EmptyView()
        }
    }
}

// MARK: - Heroes

struct ExperienceHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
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

    private var heroCount: Int {
        switch style {
        case .livingCinema: 5
        case .spatialGlass: 3
        default: 1
        }
    }

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }
    private var items: [ShelfItem] { shelf.items }
    private var accent: Color { style.accent(in: theme) }

    private func gestures(_ view: some View, _ item: ShelfItem) -> some View {
        view
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("heroCard")
    }

    private func caption(_ item: ShelfItem, size: CGFloat = 26, weight: Font.Weight = .bold) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.title).font(.system(size: size, weight: weight)).lineLimit(2)
            Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(BrowseFont.body).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    @ViewBuilder
    private var hero: some View {
        let first = items[0]
        switch style {
        case .pureLiquid:
            // A thick glass slab holding the cover; reflections glide over both.
            let slab = RoundedRectangle(cornerRadius: 32, style: .continuous)
            gestures(
                VStack(alignment: .leading, spacing: 12) {
                    ArtTile(item: first, width: inner - 24, height: (inner - 24) * 0.82, shape: RoundedRectangle(cornerRadius: 22, style: .continuous),
                            pixels: ArtworkSize.header)
                        .liquidSheen(in: RoundedRectangle(cornerRadius: 22, style: .continuous), strength: 0.6, phase: 0.5)
                    caption(first, size: 24, weight: .light).padding(.horizontal, 6).padding(.bottom, 6)
                }
                .padding(12)
                .glassSurface(in: slab)
                .liquidSheen(in: slab)
                .shadow(color: accent.opacity(0.25), radius: 30, y: 14), first)
                .padding(.horizontal, BrowseMetrics.gutter)
        case .auroraFlow:
            gestures(
                VStack(alignment: .leading, spacing: 12) {
                    ArtTile(item: first, width: inner, height: inner * 0.66, shape: RoundedRectangle(cornerRadius: 30, style: .continuous),
                            pixels: ArtworkSize.header)
                        .background {
                            // An aurora ribbon glowing out from behind the art.
                            LayoutClock { t in
                                AuroraFrame(t: t * 0.25, colors: [accent, RGB(hex: 0x8B5CF6).color, RGB(hex: 0x38BDF8).color, RGB(hex: 0x22D3A6).color])
                            }
                            .clipShape(Capsule())
                            .padding(-18)
                            .blur(radius: 26)
                            .opacity(0.85)
                        }
                    caption(first, size: 26, weight: .bold)
                }, first)
                .padding(.horizontal, BrowseMetrics.gutter)
        case .livingCinema:
            // A paging carousel of full-width posters, each drifting slowly (Ken Burns).
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(items.prefix(heroCount).enumerated()), id: \.offset) { index, item in
                        gestures(cinemaPoster(item, index: index), item)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .frame(width: width, height: width * 1.25)
        case .liquidChrome:
            let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
            gestures(
                VStack(alignment: .leading, spacing: 12) {
                    Text("FEATURED").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(3).foregroundStyle(.secondary)
                    ArtTile(item: first, width: inner, height: inner * 0.8, shape: shape, pixels: ArtworkSize.header)
                        .chromeRim(in: shape, width: 3)
                        .liquidSheen(in: shape, strength: 0.5)
                        .shadow(color: .black.opacity(0.45), radius: 20, y: 12)
                    Text(first.title.uppercased()).font(.system(size: 22, weight: .semibold, design: .monospaced)).tracking(1.5).lineLimit(2)
                    Text(ShelfLocalization.cardSubtitle(first.subtitle)).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1)
                }, first)
                .padding(.horizontal, BrowseMetrics.gutter)
        case .nebulaGlass:
            let side = inner * 0.74
            gestures(
                VStack(spacing: 16) {
                    ZStack {
                        // Two motes orbiting the orb.
                        LayoutClock { t in
                            ZStack {
                                ForEach(0..<2, id: \.self) { i in
                                    Circle().fill(i == 0 ? accent : RGB(hex: 0xA78BFA).color)
                                        .frame(width: 8, height: 8)
                                        .shadow(color: accent, radius: 6)
                                        .offset(x: side * 0.6)
                                        .rotationEffect(.radians(t * (0.35 + Double(i) * 0.15) + Double(i) * .pi))
                                }
                            }
                        }
                        ArtTile(item: first, width: side, height: side, shape: Circle(), pixels: ArtworkSize.header)
                            .padding(10)
                            .glassSurface(in: Circle(), tint: accent.opacity(0.18))
                            .shadow(color: accent.opacity(0.55), radius: 34)
                    }
                    .frame(width: side * 1.3, height: side * 1.2)
                    caption(first, size: 24, weight: .semibold).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity), first)
        case .liquidEmerald:
            gestures(
                VStack(alignment: .leading, spacing: 6) {
                    LayoutClock { t in
                        ArtTile(item: first, width: inner, height: inner * 0.92, shape: TideShape(phase: t * 0.9, amplitude: 10, depth: 0.86),
                                pixels: ArtworkSize.header)
                    }
                    .frame(width: inner, height: inner * 0.92)
                    .background(alignment: .bottom) {
                        // The water the tide line falls into.
                        LinearGradient(colors: [accent.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom).frame(height: inner * 0.2)
                            .offset(y: inner * 0.05)
                    }
                    Text(first.title).font(.system(size: 28, weight: .medium, design: .serif)).lineLimit(2)
                    Text(ShelfLocalization.cardSubtitle(first.subtitle)).font(BrowseFont.body).foregroundStyle(.secondary).lineLimit(1)
                }, first)
                .padding(.horizontal, BrowseMetrics.gutter)
        case .spatialGlass:
            // Three panes fanned in depth, the front one largest.
            let front = inner * 0.7
            ZStack {
                ForEach(Array(items.prefix(3).enumerated()).reversed(), id: \.offset) { index, item in
                    let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
                    gestures(
                        ArtTile(item: item, width: front, height: front * 1.05, shape: shape, pixels: ArtworkSize.header, overlayCaption: index == 0)
                            .padding(6)
                            .glassSurface(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                            .shadow(color: .black.opacity(0.18), radius: 24, y: 16), item)
                        .scaleEffect(1 - CGFloat(index) * 0.12)
                        .rotation3DEffect(.degrees(index == 0 ? 0 : (index == 1 ? -18 : 18)), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .offset(x: index == 0 ? 0 : (index == 1 ? -inner * 0.24 : inner * 0.24), y: CGFloat(index) * -10)
                        .zIndex(Double(3 - index))
                }
            }
            .frame(width: width, height: front * 1.12)
        case .crimsonEclipse:
            let side = inner * 0.72
            gestures(
                VStack(spacing: 18) {
                    ZStack {
                        // The corona: a turning ring of red light behind the disc.
                        LayoutClock { t in
                            Circle()
                                .stroke(AngularGradient(colors: [accent, accent.opacity(0.1), RGB(hex: 0xFF8A3D).color, accent.opacity(0.05), accent],
                                                        center: .center, angle: .degrees(t * 14)), lineWidth: 18)
                                .blur(radius: 16)
                        }
                        .frame(width: side + 26, height: side + 26)
                        ArtTile(item: first, width: side, height: side, shape: Circle(), pixels: ArtworkSize.header)
                            // The eclipse's shadow edge.
                            .overlay(Circle().fill(LinearGradient(colors: [.black.opacity(0.75), .clear], startPoint: .leading, endPoint: .center)))
                    }
                    .frame(height: side + 60)
                    Text(first.title.uppercased()).font(.system(size: 26, weight: .heavy)).tracking(1.5).lineLimit(2).multilineTextAlignment(.center)
                    Text(ShelfLocalization.cardSubtitle(first.subtitle)).font(BrowseFont.body).foregroundStyle(accent).lineLimit(1)
                }
                .frame(maxWidth: .infinity), first)
                .padding(.horizontal, BrowseMetrics.gutter)
        default:
            EmptyView()
        }
    }

    private func cinemaPoster(_ item: ShelfItem, index: Int) -> some View {
        let h = width * 1.25
        return LayoutClock { t in
            Color.clear
                .overlay {
                    ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.header, cornerRadius: 0)
                        .scaleEffect(1.12 + 0.06 * sin(t * 0.08 + Double(index)))
                        .offset(x: 14 * sin(t * 0.05 + Double(index)), y: 10 * cos(t * 0.04 + Double(index)))
                }
                .clipped()
        }
        .frame(width: width, height: h)
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text("NOW SHOWING · \(index + 1)/\(min(items.count, heroCount))")
                    .font(.system(size: 11, weight: .bold)).tracking(2).foregroundStyle(accent)
                Text(item.title).font(.system(size: 38, weight: .black).width(.condensed)).foregroundStyle(.white).lineLimit(2)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(BrowseFont.body).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
            }
            .padding(BrowseMetrics.gutter)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom))
        }
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }
}
