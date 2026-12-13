import BitChordCore
import Replay
import SwiftUI

// Ten Home layouts, each with an opening of its own and a way of drawing the shelves under it.
// They draw the feed HomeScreen loads, with the same open and menu actions. Three of them
// (Monthly Pulse, Daylight, Orbit) also read this device's listening history, and fall back to the
// feed while there is none. Nothing moves by itself, and nothing blurs while scrolling: the only
// blur is one small cover behind Afterglow, which never changes under the finger.

extension HomeStyle {
    /// The ten layouts drawn by this file.
    static let concepts: [HomeStyle] = [.monthlyPulse, .soundIndex, .glassConsole, .hello, .softPress,
                                        .afterglow, .offset, .daylight, .orbit, .strata]

    var isConcept: Bool { Self.concepts.contains(self) }

    /// The colour of the layout's own light, drawn only when no background of the listener's is on.
    var conceptTint: Color {
        let hex: UInt32 = switch self {
        case .monthlyPulse: 0xB02E32
        case .soundIndex: 0xFF7A1F
        case .glassConsole: 0xC8641F
        case .hello: 0xA0378C
        case .softPress: 0x4C5BD4
        case .afterglow: 0x2AA7B5
        case .daylight: 0xC25C6A
        case .orbit: 0x3F4C96
        case .strata: 0x2F8F6B
        default: 0x000000
        }
        return RGB(hex: hex).color
    }
}

// MARK: - Backdrop

/// The still light behind a concept layout.
struct ConceptBackdrop: View {
    let style: HomeStyle
    @Environment(\.globalBackgroundActive) private var global
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // A background the listener chose is left exactly as it is.
        if !global {
            GeometryReader { proxy in
                let w = proxy.size.width
                let tint = style.conceptTint
                ZStack {
                    switch style {
                    case .softPress:
                        // Raised surfaces only read on a page of their own shade.
                        Rectangle().fill(SoftSurface.base(colorScheme))
                    case .monthlyPulse:
                        glow(tint.opacity(0.7), x: 1, y: 0, radius: w * 0.95)
                    case .soundIndex:
                        glow(tint.opacity(0.75), x: 1.05, y: 0.12, radius: w * 0.85)
                        glow(tint.opacity(0.55), x: 0.8, y: 1.05, radius: w * 0.8)
                    case .glassConsole:
                        glow(tint.opacity(0.75), x: 0, y: 0.45, radius: w)
                        glow(tint.opacity(0.5), x: 1, y: 0.78, radius: w * 0.8)
                    case .hello:
                        glow(tint.opacity(0.65), x: 0.1, y: 0, radius: w * 0.8)
                        glow(RGB(hex: 0xC0603F).color.opacity(0.45), x: 0.75, y: 0.02, radius: w * 0.55)
                    case .afterglow:
                        glow(tint.opacity(0.55), x: 0.2, y: 0.22, radius: w)
                        glow(RGB(hex: 0x2D4D9C).color.opacity(0.5), x: 0.95, y: 0.5, radius: w * 0.9)
                    case .daylight:
                        LinearGradient(colors: DaylightSky.now.map { $0.opacity(0.7) } + [.clear], startPoint: .top, endPoint: .bottom)
                    case .orbit:
                        glow(tint.opacity(0.6), x: 0.46, y: 0.3, radius: w)
                    case .strata:
                        glow(tint.opacity(0.35), x: 0.5, y: 0, radius: w)
                    default:
                        EmptyView()
                    }
                }
            }
        }
    }

    private func glow(_ color: Color, x: CGFloat, y: CGFloat, radius: CGFloat) -> some View {
        RadialGradient(colors: [color, .clear], center: UnitPoint(x: x, y: y), startRadius: 0, endRadius: radius)
    }
}

/// Daylight's sky for the hour it is.
enum DaylightSky {
    static func colors(hour: Int) -> [Color] {
        let hexes: [UInt32] = switch hour {
        case 5..<11: [0x6FA8DC, 0xF2C09A]
        case 11..<17: [0x3D8BD9, 0x8FD0E8]
        case 17..<21: [0x4B3A7A, 0xD9744F]
        default: [0x141A44, 0x3A1C46]
        }
        return hexes.map { RGB(hex: $0).color }
    }

    static var now: [Color] { colors(hour: Calendar.current.component(.hour, from: .now)) }

    static func partOfDay(hour: Int) -> String {
        switch hour {
        case 5..<12: "Morning"
        case 12..<17: "Afternoon"
        case 17..<22: "Evening"
        default: "Night"
        }
    }
}

// MARK: - Pieces

private extension Color {
    /// This colour with `amount` (0…1) of another mixed in, still following light and dark.
    /// (`Color.mix` needs iOS 18.)
    @MainActor func blended(with other: Color, _ amount: Double) -> Color {
        let base = UIColor(self), added = UIColor(other)
        return Color(uiColor: UIColor { traits in
            var a: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) = (0, 0, 0, 0), b = a
            base.resolvedColor(with: traits).getRed(&a.r, green: &a.g, blue: &a.b, alpha: &a.a)
            added.resolvedColor(with: traits).getRed(&b.r, green: &b.g, blue: &b.b, alpha: &b.a)
            let t = CGFloat(amount)
            return UIColor(red: a.r + (b.r - a.r) * t, green: a.g + (b.g - a.g) * t, blue: a.b + (b.b - a.b) * t, alpha: 1)
        })
    }
}

private extension View {
    func conceptCard(_ item: ShelfItem, id: String = "shelfCard", onOpen: @escaping (ShelfItem) -> Void,
                     onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }

    /// A flat translucent panel: it looks like glass over a still background and costs nothing.
    func pane(_ radius: CGFloat, strength: Double = 0.07) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(shape.fill(Color.primary.opacity(strength)))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.11), lineWidth: 0.8))
    }
}

private struct ConceptCover: View {
    let url: String?
    var pixels = ArtworkSize.card
    var corner: CGFloat = 10

    var body: some View {
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

private struct ConceptText: View {
    let item: ShelfItem
    var titleFont: Font = .subheadline.weight(.semibold)

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title).font(titleFont).lineLimit(1)
            let sub = ShelfLocalization.cardSubtitle(item.subtitle)
            if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A round button of a fixed size, filled or as a faint disc.
private struct RoundKey: View {
    let symbol: String
    let label: String
    var size: CGFloat = 48
    var fill: Color = Color.primary.opacity(0.1)
    var ink: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background(Circle().fill(fill))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct SectionTitle: View {
    let text: String
    var font: Font = .title3.weight(.bold)

    var body: some View {
        Text(text)
            .font(font)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 8)
            .padding(.bottom, 12)
    }
}

/// A row of cards that slides sideways.
private struct ConceptRun<Card: View>: View {
    let items: [ShelfItem]
    var spacing: CGFloat = 12
    var alignment: VerticalAlignment = .top
    @ViewBuilder let card: (Int, ShelfItem) -> Card

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: alignment, spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .prefetchingCovers(after: position, in: items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

// MARK: - Headings

struct ConceptShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        switch style {
        case .soundIndex:
            VStack(alignment: .leading, spacing: 8) {
                Rectangle().fill(style.accent(in: theme)).frame(width: 48, height: 2)
                Text(title.uppercased()).font(.footnote.weight(.bold)).tracking(3.5).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 8)
            .padding(.bottom, 12)
        case .afterglow:
            SectionTitle(text: title, font: .subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        case .offset:
            SectionTitle(text: title, font: .system(size: 26, weight: .heavy))
        case .daylight:
            SectionTitle(text: title, font: .title2.weight(.light))
        case .hello:
            SectionTitle(text: title, font: .title2.weight(.semibold))
        default:
            SectionTitle(text: title)
        }
    }
}

// MARK: - Shelves

struct ConceptShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    private var pageWidth: CGFloat { BrowseMetrics.pageWidth(width) - 24 }

    var body: some View {
        if style == .strata {
            StrataSheet(title: ShelfLocalization.title(shelf.title), items: shelf.items, depth: index,
                        onOpen: onOpen, onMenu: onMenu)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ConceptShelfHeader(style: style, shelf: shelf)
                content
            }
            .padding(.bottom, BrowseMetrics.shelfBottom)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .monthlyPulse:
            if shelf.isMostlySongs {
                RankedSongs(items: shelf.items, width: width, onOpen: onOpen, onMenu: onMenu)
            } else {
                RankedCards(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
            }
        case .soundIndex:
            SidewaysPages(items: shelf.items, perPage: 3, pageWidth: pageWidth, spacing: 12) { _, page in
                VStack(spacing: 10) {
                    ForEach(Array(page.enumerated()), id: \.offset) { _, item in
                        IndexRow(item: item).conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
        case .glassConsole:
            ConceptRun(items: shelf.items) { _, item in
                VStack(alignment: .leading, spacing: 10) {
                    ConceptCover(url: item.thumbnailUrl, corner: 18).frame(width: 132, height: 132)
                    ConceptText(item: item)
                }
                .padding(12)
                .frame(width: 156)
                .pane(28)
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        case .hello:
            SidewaysPages(items: shelf.items, perPage: 3, pageWidth: pageWidth, spacing: 12) { _, page in
                VStack(spacing: 12) {
                    ForEach(Array(page.enumerated()), id: \.offset) { _, item in
                        PlayRow(item: item).conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
        case .softPress:
            ConceptRun(items: shelf.items, spacing: 18) { _, item in
                VStack(alignment: .leading, spacing: 10) {
                    ConceptCover(url: item.thumbnailUrl, corner: 16)
                        .frame(width: 120, height: 120)
                        .padding(8)
                        .modifier(SoftSurface(radius: 22, pressed: true))
                    ConceptText(item: item)
                }
                .padding(12)
                .frame(width: 160)
                .modifier(SoftSurface(radius: 26))
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                .padding(.vertical, 10)
            }
        case .afterglow:
            ConceptRun(items: shelf.items, spacing: 14) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    ConceptCover(url: item.thumbnailUrl, corner: 16).frame(width: 108, height: 108)
                    Text(item.title).font(.caption.weight(.medium)).lineLimit(1)
                }
                .frame(width: 108)
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        case .offset:
            // A large cover, then a small one dropped below the line, and so on.
            ConceptRun(items: shelf.items, spacing: 18) { position, item in
                let large = position.isMultiple(of: 2)
                let side: CGFloat = large ? 190 : 118
                VStack(alignment: .leading, spacing: 8) {
                    ConceptCover(url: item.thumbnailUrl, corner: 4).frame(width: side, height: large ? 230 : side)
                    ConceptText(item: item)
                }
                .frame(width: side)
                .padding(.top, large ? 0 : 64)
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        case .daylight:
            SidewaysPages(items: shelf.items, perPage: 3, pageWidth: pageWidth, spacing: 12) { _, page in
                VStack(spacing: 10) {
                    ForEach(Array(page.enumerated()), id: \.offset) { _, item in
                        RoundRow(item: item).conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
        case .orbit:
            ConceptRun(items: shelf.items, spacing: 14, alignment: .center) { position, item in
                let side: CGFloat = position.isMultiple(of: 2) ? 132 : 100
                VStack(spacing: 8) {
                    ConceptCover(url: item.thumbnailUrl, corner: side / 2).frame(width: side, height: side)
                    Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                }
                .frame(width: side)
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        default:
            EmptyView()
        }
    }
}

/// Sound Index's row: a wide picture, a name, a line about it.
private struct IndexRow: View {
    let item: ShelfItem

    var body: some View {
        HStack(spacing: 14) {
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 12).frame(width: 96, height: 62)
            ConceptText(item: item, titleFont: .headline)
            Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).accessibilityHidden(true)
        }
        .padding(8)
        .padding(.trailing, 6)
        .pane(18, strength: 0.06)
    }
}

/// Hello's row: a rounded cover and a round play button.
private struct PlayRow: View {
    let item: ShelfItem

    var body: some View {
        HStack(spacing: 14) {
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 18).frame(width: 64, height: 64)
            ConceptText(item: item, titleFont: .body.weight(.semibold))
            Image(systemName: item.videoId != nil ? "play.fill" : "chevron.right")
                .font(.subheadline.weight(.semibold))
                .frame(width: 42, height: 42)
                .background(Circle().fill(Color.primary.opacity(0.1)))
                .accessibilityHidden(true)
        }
    }
}

/// Daylight's row: a round cover on a soft pill.
private struct RoundRow: View {
    let item: ShelfItem

    var body: some View {
        HStack(spacing: 14) {
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 26).frame(width: 52, height: 52)
            ConceptText(item: item, titleFont: .body.weight(.semibold))
            Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .padding(10)
        .padding(.trailing, 6)
        .pane(24, strength: 0.08)
    }
}

/// Songs numbered, four to a column.
private struct RankedSongs: View {
    let items: [ShelfItem]
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        SidewaysPages(items: items, perPage: 4, pageWidth: BrowseMetrics.pageWidth(width) - 24, spacing: 16) { start, page in
            VStack(spacing: 0) {
                ForEach(Array(page.enumerated()), id: \.offset) { offset, item in
                    HStack(spacing: 12) {
                        ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 7).frame(width: 46, height: 46)
                        Text("\(start + offset + 1)").font(.headline).monospacedDigit().frame(minWidth: 22)
                        ConceptText(item: item, titleFont: .subheadline.weight(.medium))
                        if let onMenu, item.hasCardMenu {
                            RoundKey(symbol: "ellipsis", label: "More for \(item.title)", size: 36, fill: .clear) { onMenu(item) }
                        }
                    }
                    .padding(.vertical, 7)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 0.5).padding(.leading, 92) }
                    .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
    }
}

/// Tall cards with their place in the list set large.
private struct RankedCards: View {
    let items: [ShelfItem]
    var numbered = true
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        ConceptRun(items: items) { position, item in
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.header, corner: 18)
                .frame(width: 142, height: 196)
                .overlay {
                    LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .clear, location: 0.35),
                                           .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.82), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .overlay(alignment: .topLeading) {
                    if numbered {
                        Text("\(position + 1)").font(.system(size: 44, weight: .heavy)).foregroundStyle(.white).padding(.leading, 12)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.bold)).lineLimit(2)
                        Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).opacity(0.85).lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                }
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
        }
    }
}

/// Strata's shelf: a sheet laid over the one above it.
private struct StrataSheet: View {
    let title: String
    let items: [ShelfItem]
    let depth: Int
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Four shades, repeating; all close enough to the canvas that the theme's text stays legible.
        let mixes = colorScheme == .dark ? [0.52, 0.4, 0.28, 0.16] : [0.12, 0.2, 0.29, 0.37]
        let base = HomeStyle.strata.canvas
        let shape = UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: title).padding(.top, 12)
            ConceptRun(items: items) { _, item in
                VStack(alignment: .leading, spacing: 7) {
                    ConceptCover(url: item.thumbnailUrl, corner: 18).frame(width: 124, height: 104)
                    Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                }
                .frame(width: 124)
                .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        }
        .padding(.bottom, 44)
        .background {
            shape.fill(base.blended(with: HomeStyle.strata.conceptTint, mixes[abs(depth) % mixes.count]))
                .shadow(color: .black.opacity(0.28), radius: 12, y: -6)
        }
        .overlay(shape.stroke(Color.primary.opacity(0.14), lineWidth: 0.6))
        // The next sheet slides over this one's foot.
        .padding(.bottom, -24)
    }
}

/// Soft Press's surface: raised off the page, or pressed into it.
private struct SoftSurface: ViewModifier {
    let radius: CGFloat
    var pressed = false
    @Environment(\.colorScheme) private var colorScheme

    @MainActor static func base(_ scheme: ColorScheme) -> Color {
        HomeStyle.softPress.canvas.blended(with: scheme == .dark ? .white : .black, scheme == .dark ? 0.09 : 0.08)
    }

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        let shade = Color.black.opacity(dark ? 0.6 : 0.17)
        let light = Color.white.opacity(dark ? 0.07 : 0.9)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            if pressed {
                shape.fill(Self.base(colorScheme)
                    .shadow(.inner(color: shade, radius: 5, x: 4, y: 4))
                    .shadow(.inner(color: light, radius: 5, x: -4, y: -4)))
            } else {
                shape.fill(Self.base(colorScheme))
                    .shadow(color: shade, radius: 8, x: 6, y: 6)
                    .shadow(color: light, radius: 8, x: -6, y: -6)
            }
        }
    }
}

// MARK: - Openings

/// The layouts with one large card let you swipe through the first few picks.
private struct HeroPager<Card: View>: View {
    static var limit: Int { 5 }

    let items: [ShelfItem]
    @ViewBuilder let card: (ShelfItem) -> Card

    @State private var page: Int? = 0

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                        card(item)
                            .containerRelativeFrame(.horizontal)
                            .id(position)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
            // Edge to edge, so the next card slides in from the side of the screen.
            .padding(.horizontal, -BrowseMetrics.gutter)
            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(items.indices, id: \.self) { position in
                        Capsule()
                            .fill(Color.primary.opacity(position == page ?? 0 ? 0.85 : 0.25))
                            .frame(width: position == page ?? 0 ? 16 : 6, height: 6)
                    }
                }
                .animation(.snappy(duration: 0.2), value: page)
                .accessibilityHidden(true)
            }
        }
    }
}

extension EnvironmentValues {
    /// The listener's liked songs, for a layout that gives them a row of their own.
    @Entry var homeLikedShelf: HomeShelf?
}

/// The top of a concept layout: its own opening, then the first shelf in the layout's rows.
struct ConceptHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.homeLikedShelf) private var liked
    /// This month's listening, for the layouts that are built from it.
    @State private var month: ReplaySummary?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }
    private var accent: Color { style.accent(in: theme) }
    private var lead: ShelfItem? { shelf.items.first }
    private var picks: [ShelfItem] { Array(shelf.items.prefix(HeroPager<EmptyView>.limit)) }
    private var name: String? {
        model.accounts.activeProfile?.name.split(separator: " ").first.map(String.init)
    }
    private var hour: Int { Calendar.current.component(.hour, from: .now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            opening
            if style != .strata, let rest = remainder {
                ConceptShelfRow(style: style, shelf: rest, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
            } else if style == .strata {
                StrataSheet(title: ShelfLocalization.title(shelf.title), items: shelf.items, depth: 0,
                            onOpen: onOpen, onMenu: onMenu)
            }
        }
        .task(id: style) {
            guard [.monthlyPulse, .daylight, .orbit].contains(style) else { return }
            let stats = model.replayStats
            month = await Task.detached(priority: .userInitiated) { stats.summary(for: .thisMonth) }.value
        }
    }

    /// What the opening didn't already show of the first shelf.
    private var remainder: HomeShelf? {
        let shown = switch style {
        case .glassConsole: 3
        case .hello, .daylight: picks.count
        case .softPress: 1
        case .afterglow: 6
        case .offset: 4
        default: 0
        }
        let items = Array(shelf.items.dropFirst(shown))
        guard !items.isEmpty else { return nil }
        return HomeShelf(title: shelf.title, items: items, subtitle: shelf.subtitle)
    }

    @ViewBuilder
    private var opening: some View {
        switch style {
        case .monthlyPulse: pulse
        case .soundIndex: soundIndex
        case .glassConsole: console
        case .hello: hello
        case .softPress: softPress
        case .afterglow: afterglow
        case .offset: offset
        case .daylight: daylight
        case .orbit: orbit
        case .strata:
            VStack(alignment: .leading, spacing: 4) {
                Text("Layers of now").font(.system(size: 30, weight: .bold)).accessibilityAddTraits(.isHeader)
                Text("Every shelf a sheet, one over the next.").font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.vertical, 16)
        default: EmptyView()
        }
    }

    // MARK: Monthly Pulse

    private var pulse: some View {
        let monthName = Date.now.formatted(.dateTime.month(.wide))
        return VStack(alignment: .leading, spacing: 0) {
            Group {
                if let month, !month.isEmpty {
                    Text("You listened for \(Text("\(month.minutes.formatted()) minutes").foregroundStyle(.primary)) this \(monthName).")
                } else {
                    Text("Play something, and your \(monthName) shows up here.")
                }
            }
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .contentShape(Rectangle())
            .onTapGesture { model.router.open(.replay) }
            if let liked, !liked.items.isEmpty {
                SectionTitle(text: "Your liked songs")
                RankedCards(items: liked.items, numbered: false, onOpen: onOpen, onMenu: onMenu)
                    .padding(.bottom, BrowseMetrics.shelfBottom)
            } else if let month, !month.artists.isEmpty {
                // Signed out, or nothing liked yet.
                SectionTitle(text: "Your top artists")
                RankedCards(items: month.artists.prefix(8).map(Self.item(artist:)), onOpen: onOpen, onMenu: onMenu)
                    .padding(.bottom, BrowseMetrics.shelfBottom)
            }
            if let month, !month.songs.isEmpty {
                SectionTitle(text: "Your top songs")
                RankedSongs(items: month.songs.prefix(12).map(Self.item(song:)), width: width, onOpen: onOpen, onMenu: onMenu)
                    .padding(.bottom, BrowseMetrics.shelfBottom)
            }
        }
    }

    private static func item(artist: ReplayRankedEntry) -> ShelfItem {
        ShelfItem(title: artist.title, subtitle: "\((artist.ms / 60_000).formatted()) min",
                  thumbnailUrl: artist.artworkUrl, videoId: nil, browseId: artist.browseId)
    }

    private static func item(song: ReplayRankedSong) -> ShelfItem {
        ShelfItem(title: song.song.title, subtitle: "\(song.song.artist) · \(song.plays) plays",
                  thumbnailUrl: song.song.thumbnailUrl, videoId: song.song.videoId, browseId: nil)
    }

    // MARK: Sound Index

    private var soundIndex: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SOUNDS")
                .font(.system(size: 76, weight: .black).width(.compressed))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(accent).frame(width: 64, height: 2)
            Text("PICKED FOR YOU").font(.footnote.weight(.bold)).tracking(5)
            Text("Start with one of these.").font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    // MARK: Glass Console

    private var console: some View {
        let playing = model.player.currentSong
        return VStack(spacing: 14) {
            VStack(spacing: 20) {
                if let playing {
                    consoleHeader(art: playing.thumbnailUrl, eyebrow: "Continue listening", title: "\(playing.title) · \(playing.artist)")
                } else if let lead {
                    consoleHeader(art: lead.thumbnailUrl, eyebrow: "Start here", title: lead.title)
                        .conceptCard(lead, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
                ZStack {
                    Circle().fill(Color.primary.opacity(0.05))
                    Circle().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                    RoundKey(symbol: model.player.isPlaying ? "pause.fill" : "play.fill",
                             label: model.player.isPlaying ? "Pause" : "Play", size: 90,
                             fill: .primary, ink: colorScheme == .dark ? .black : .white) {
                        if playing != nil { model.player.togglePlayPause() } else if let lead { onOpen(lead) }
                    }
                    likeKey(size: 44)
                        .offset(y: -72)
                    RoundKey(symbol: "forward.fill", label: "Next", size: 44, fill: .clear) { _ = model.player.next() }
                        .offset(x: 72)
                    RoundKey(symbol: "shuffle", label: "Shuffle", size: 44, fill: .clear) { model.player.toggleShuffle() }
                        .offset(y: 72)
                    RoundKey(symbol: "backward.fill", label: "Previous", size: 44, fill: .clear) { _ = model.player.previous() }
                        .offset(x: -72)
                }
                .frame(width: 196, height: 196)
                HStack(spacing: 0) {
                    consoleKey("square.stack", "Library") { model.router.select(.library) }
                    consoleKey("safari", "Explore") { model.router.select(.explore) }
                    consoleKey("magnifyingglass", "Search") { model.router.select(.search) }
                    consoleKey("clock", "History") { model.router.open(.history) }
                }
            }
            .padding(20)
            .pane(40)
            HStack(spacing: 14) {
                ForEach(Array(shelf.items.dropFirst().prefix(2).enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 12) {
                        ConceptText(item: item)
                        HStack {
                            ConceptCover(url: item.thumbnailUrl, corner: 16).frame(width: 64, height: 64)
                            Spacer(minLength: 0)
                            Image(systemName: "play.fill").frame(width: 44, height: 44)
                                .background(Circle().fill(Color.primary.opacity(0.1))).accessibilityHidden(true)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .pane(30)
                    .conceptCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// The layouts' heart: filled while the playing song is liked.
    private func likeKey(size: CGFloat) -> some View {
        let liked = model.player.currentSong.map { model.player.likeStatus(of: $0) == .like } ?? false
        return RoundKey(symbol: liked ? "heart.fill" : "heart", label: liked ? "Remove like" : "Like", size: size,
                        fill: .clear, ink: liked ? .pink : .primary) {
            guard model.player.currentSong != nil else { return }
            Haptics.shared.play(liked ? .toggleOff : .toggleOn)
            _ = model.player.toggleLike()
        }
    }

    private func consoleHeader(art: String?, eyebrow: String, title: String) -> some View {
        HStack(spacing: 14) {
            ConceptCover(url: art, pixels: ArtworkSize.row, corner: 14).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow).font(.caption).foregroundStyle(.secondary)
                Text(title).font(.headline).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func consoleKey(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            RoundKey(symbol: symbol, label: label, size: 54, action: action)
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Hello

    private var hello: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                ConceptCover(url: model.accounts.activeProfile?.avatar, pixels: ArtworkSize.row, corner: 28)
                    .frame(width: 56, height: 56)
                Spacer()
                RoundKey(symbol: "magnifyingglass", label: "Search") { model.router.select(.search) }
                RoundKey(symbol: "heart", label: "Library") { model.router.select(.library) }
            }
            Group {
                if let name {
                    Text("Hey, \(Text(name).foregroundStyle(LinearGradient(colors: [RGB(hex: 0xE8608A).color, RGB(hex: 0xF59A3C).color], startPoint: .leading, endPoint: .trailing)))")
                } else {
                    Text("Hey there")
                }
            }
            .font(.system(size: 34, weight: .bold))
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
            if !picks.isEmpty { HeroPager(items: picks) { featureCard($0) } }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 22)
    }

    /// The large card, always warm with dark text, whatever the theme.
    private func featureCard(_ item: ShelfItem) -> some View {
        let ink = RGB(hex: 0x1E1207).color
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.title).font(.title2.weight(.bold)).lineLimit(2)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.footnote.weight(.medium)).opacity(0.8).lineLimit(2)
                Spacer(minLength: 0)
                Image(systemName: "play.fill").foregroundStyle(.white).frame(width: 50, height: 50)
                    .background(Circle().fill(ink)).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.header, corner: 22).frame(width: 140, height: 154)
        }
        .foregroundStyle(ink)
        .padding(18)
        .frame(height: 190)
        .background(LinearGradient(colors: [RGB(hex: 0xFFC276).color, RGB(hex: 0xFF8E6E).color], startPoint: .leading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .conceptCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
    }

    // MARK: Soft Press

    private var softPress: some View {
        let playing = model.player.currentSong
        let greeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
        return VStack(spacing: 20) {
            Text(greeting).font(.system(size: 28, weight: .bold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                ConceptCover(url: playing?.thumbnailUrl ?? lead.thumbnailUrl, pixels: ArtworkSize.header, corner: 90)
                    .frame(width: 180, height: 180)
                    .padding(14)
                    .modifier(SoftSurface(radius: 104, pressed: true))
                    .padding(16)
                    .modifier(SoftSurface(radius: 120))
                    .conceptCard(lead, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                VStack(spacing: 4) {
                    Text(playing?.title ?? lead.title).font(.title3.weight(.bold)).lineLimit(1)
                    Text(playing?.artist ?? ShelfLocalization.cardSubtitle(lead.subtitle)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 28) {
                    softKey("shuffle", "Shuffle", 54) { model.player.toggleShuffle() }
                    RoundKey(symbol: model.player.isPlaying ? "pause.fill" : "play.fill",
                             label: model.player.isPlaying ? "Pause" : "Play", size: 72, fill: accent, ink: .white) {
                        if playing != nil { model.player.togglePlayPause() } else { onOpen(lead) }
                    }
                    likeKey(size: 54).modifier(SoftSurface(radius: 27))
                }
            }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func softKey(_ symbol: String, _ label: String, _ size: CGFloat, action: @escaping () -> Void) -> some View {
        RoundKey(symbol: symbol, label: label, size: size, fill: .clear, action: action)
            .modifier(SoftSurface(radius: size / 2))
    }

    // MARK: Afterglow

    @ViewBuilder
    private var afterglow: some View {
        if let lead {
            VStack(spacing: 18) {
                Text("Picked for you").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                VStack(spacing: 18) {
                    ConceptCover(url: lead.thumbnailUrl, pixels: ArtworkSize.header, corner: 22)
                        .frame(width: 240, height: 240)
                        .shadow(color: .black.opacity(0.4), radius: 26, y: 18)
                        // The cover's own colour spilling around it: one tiny copy, blurred once.
                        .background {
                            ArtworkImage(lead.thumbnailUrl, pixels: 48, cornerRadius: 0)
                                .frame(width: 260, height: 260)
                                .blur(radius: 60)
                                .opacity(0.8)
                        }
                    VStack(spacing: 4) {
                        Text(lead.title).font(.system(size: 30, weight: .bold)).multilineTextAlignment(.center).lineLimit(2)
                        Text(ShelfLocalization.cardSubtitle(lead.subtitle)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Image(systemName: "play.fill").font(.title)
                        .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                        .frame(width: 78, height: 78)
                        .background(Circle().fill(Color.primary))
                        .accessibilityHidden(true)
                }
                .conceptCard(lead, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                HStack(spacing: 12) {
                    ForEach(Array(shelf.items.dropFirst().prefix(5).enumerated()), id: \.offset) { _, item in
                        ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 12)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: 62)
                            .conceptCard(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
                .padding(.top, 12)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 16)
            .padding(.bottom, 34)
        }
    }

    // MARK: Offset

    private var offset: some View {
        let gap: CGFloat = 18
        let wide = (inner - gap) * 0.62
        let narrow = inner - gap - wide
        let items = Array(shelf.items.prefix(4))
        func piece(_ position: Int, _ w: CGFloat, _ h: CGFloat) -> some View {
            Group {
                if position < items.count {
                    VStack(alignment: .leading, spacing: 8) {
                        ConceptCover(url: items[position].thumbnailUrl, pixels: ArtworkSize.header, corner: 4).frame(width: w, height: h)
                        ConceptText(item: items[position])
                    }
                    .frame(width: w)
                    .conceptCard(items[position], id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
        return VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .lastTextBaseline) {
                Text("Listen\n\(Text("slowly.").fontWeight(.light))")
                    .font(.system(size: 44, weight: .heavy))
                    .tracking(-1.4)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: gap) {
                piece(0, wide, wide * 1.28)
                piece(1, narrow, narrow).padding(.top, 78)
            }
            HStack(alignment: .top, spacing: gap) {
                piece(2, narrow, narrow).padding(.top, 34)
                piece(3, wide, wide * 1.1)
            }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 10)
        .padding(.bottom, 34)
    }

    // MARK: Daylight

    private var daylight: some View {
        let hours = month?.hourOfDay ?? []
        let peak = max(hours.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(date: .omitted, time: .shortened)).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Text(DaylightSky.partOfDay(hour: hour)).font(.system(size: 46, weight: .light)).accessibilityAddTraits(.isHeader)
            }
            if hours.count == 24, hours.contains(where: { $0 > 0 }) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(0..<24, id: \.self) { slot in
                            Capsule()
                                .fill(Color.primary.opacity(slot == hour ? 1 : 0.32))
                                .frame(maxWidth: .infinity)
                                .frame(height: 6 + 52 * CGFloat(hours[slot]) / CGFloat(peak))
                        }
                    }
                    .frame(height: 58, alignment: .bottom)
                    Text("When you listen this month").font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("When you listen this month")
            }
            if !picks.isEmpty {
                HeroPager(items: picks) { item in
                    daylightCard(item, eyebrow: item == lead ? "Right now" : "Up next")
                }
            }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 10)
        .padding(.bottom, 22)
    }

    private func daylightCard(_ item: ShelfItem, eyebrow: LocalizedStringKey) -> some View {
        HStack(spacing: 18) {
            ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.header, corner: 20).frame(width: 136, height: 136)
            VStack(alignment: .leading, spacing: 6) {
                Text(eyebrow).font(.caption.weight(.semibold)).foregroundStyle(accent)
                Text(item.title).font(.title3.weight(.bold)).lineLimit(3)
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                    .frame(width: 46, height: 46).background(Circle().fill(Color.primary)).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 136)
        }
        .padding(16)
        .pane(30, strength: 0.1)
        .conceptCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
    }

    // MARK: Orbit

    /// Centre and size of each circle, on a 390 × 350 field.
    private static let orbits: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (180, 176, 190), (314, 74, 104), (78, 312, 112), (294, 304, 128), (66, 80, 80), (186, 332, 70),
    ]

    private var orbit: some View {
        let artists = month?.artists ?? []
        // Without enough history the circles are the first shelf's covers.
        let circles = artists.count >= 3 ? artists.prefix(6).map(Self.item(artist:)) : Array(shelf.items.prefix(6))
        let scale = min(width / 390, 1.3)
        return VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your orbit").font(.system(size: 32, weight: .bold)).accessibilityAddTraits(.isHeader)
                Text(artists.count >= 3 ? "Bigger circle, more minutes this month." : "Your artists gather here as you listen.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            ZStack {
                ForEach(Array(circles.enumerated()), id: \.offset) { position, item in
                    let spot = Self.orbits[position]
                    let side = spot.size * scale
                    ConceptCover(url: item.thumbnailUrl, pixels: ArtworkSize.card, corner: side / 2)
                        .frame(width: side, height: side)
                        .overlay { Circle().fill(.black.opacity(0.38)) }
                        .overlay {
                            VStack(spacing: 2) {
                                Text(item.title).font(.system(size: side > 90 ? 15 : 11, weight: .bold)).lineLimit(2)
                                if side > 100, artists.count >= 3 { Text(item.subtitle).font(.caption2) }
                            }
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .padding(6)
                        }
                        .overlay { Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1) }
                        .conceptCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .position(x: spot.x * scale, y: spot.y * scale)
                }
            }
            .frame(width: 390 * scale, height: 380 * scale)
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 10)
        .padding(.bottom, 12)
    }
}
