import BitChordCore
import InnerTube
import SwiftUI

// The four premium Home layouts. Like the others they draw the feed HomeScreen loads, in its order,
// with the same open and menu actions, and follow the theme. Each changes how Home is moved
// through, not only how it looks; nothing here moves by itself.
//
// - Spotlight: one shelf at a time. Tabs switch shelves; the covers page under a light on a stage.
// - Chapters: every shelf a numbered chapter, and the page settles on a chapter's opening.
// - Typeset: titles set large like a type specimen; the covers are small plates beside them.
// - Glass Gallery: every shelf on a glass slab tinted by its own cover, two rows deep.

extension HomeStyle {
    /// The four premium layouts, drawn by this file.
    var isPremium: Bool {
        switch self {
        case .spotlight, .chapters, .typeset, .glassGallery: true
        default: false
        }
    }

    /// Spotlight draws the whole feed itself: its tabs need every shelf.
    var drawsWholeFeed: Bool { self == .spotlight }

    /// Chapters settles the page on each shelf's opening.
    var snapsToShelves: Bool { self == .chapters }
}

private extension View {
    func premiumCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given.
private struct Plate: View {
    let url: String?
    var pixels = ArtworkSize.card
    var body: some View {
        Color.clear.overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }.clipped()
    }
}

/// The settling the page does under Chapters; free scrolling everywhere else.
struct HomeScrollBehavior: ScrollTargetBehavior {
    let snaps: Bool
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard snaps else { return }
        ViewAlignedScrollTargetBehavior(limitBehavior: .never).updateTarget(&target, context: context)
    }
}

// MARK: - Headers

struct PremiumShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        let subtitle = shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle)
        Group {
            switch style {
            case .chapters:
                HStack(alignment: .lastTextBaseline, spacing: 14) {
                    Text(String(format: "%02d", index + 1))
                        .font(.system(size: 72, weight: .thin, design: .serif)).fontDesign(.serif)
                        .foregroundStyle(theme.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Eyebrow("Chapter \(index + 1)", color: .secondary)
                        Text(title).displayFont(26, weight: .semibold).lineLimit(2).accessibilityAddTraits(.isHeader)
                    }
                }
            case .typeset:
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(String(format: "%02d", index + 1)).font(.caption.monospaced().weight(.bold)).foregroundStyle(theme.accentColor)
                        Rectangle().fill(Color.primary.opacity(0.4)).frame(height: 0.75)
                        if let subtitle { Text(subtitle.uppercased()).font(.caption2.weight(.semibold)).tracking(1.2).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    .accessibilityHidden(true)
                    Text(title).font(.system(size: 34, weight: .black).width(.condensed)).fontWidth(.condensed).lineLimit(2).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                }
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }
}

// MARK: - Rows

struct PremiumShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        Group {
            switch style {
            case .chapters: ChapterBlock(shelf: shelf, index: index, width: width, lead: false, onOpen: onOpen, onMenu: onMenu)
            case .typeset: TypesetBlock(shelf: shelf, index: index, width: width, onOpen: onOpen, onMenu: onMenu)
            case .glassGallery: GlassSlab(shelf: shelf, index: index, width: width, tall: false, onOpen: onOpen, onMenu: onMenu)
            default:
                // Spotlight draws the whole feed itself; a lone shelf (Recents) is a plain row.
                VStack(alignment: .leading, spacing: 0) {
                    PremiumShelfHeader(style: style, shelf: shelf, index: index)
                    SpotlightShelfRow(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }
}

/// Chapters: the chapter's opening (number, title), its lead release wide, three more beneath.
private struct ChapterBlock: View {
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let lead: Bool
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        let items = shelf.items
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(Color.primary.opacity(0.18)).frame(height: 0.75).padding(.horizontal, BrowseMetrics.gutter)
            PremiumShelfHeader(style: .chapters, shelf: shelf, index: index)
            if let first = items.first {
                let h = lead ? inner : inner * 0.6
                VStack(alignment: .leading, spacing: 8) {
                    Plate(url: first.thumbnailUrl, pixels: ArtworkSize.header)
                        .frame(width: inner, height: h)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    Text(first.title).displayFont(lead ? 24 : 20, weight: .semibold).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).italic().foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
                .contentShape(Rectangle())
                .premiumCard(first, id: lead ? "heroCard" : "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
            let rest = Array(items.dropFirst().prefix(3))
            if !rest.isEmpty {
                let side = (inner - 20) / 3
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(rest.enumerated()), id: \.offset) { position, item in
                        VStack(alignment: .leading, spacing: 5) {
                            Plate(url: item.thumbnailUrl).frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text("\(index + 1).\(position + 2)").font(.caption2.monospaced()).foregroundStyle(theme.accentColor)
                            Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                        }
                        .frame(width: side, alignment: .leading)
                        .premiumCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
    }
}

/// Typeset: large set titles, each with its number and a small cover plate at the end of the line.
private struct TypesetBlock: View {
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PremiumShelfHeader(style: .typeset, shelf: shelf, index: index)
            ForEach(Array(shelf.items.prefix(6).enumerated()), id: \.offset) { position, item in
                HStack(alignment: .center, spacing: 12) {
                    Text(String(format: "%02d", position + 1))
                        .font(.caption.monospaced().weight(.semibold)).foregroundStyle(.secondary)
                        .frame(width: 22, alignment: .leading)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .font(.system(size: position == 0 ? 30 : 24, weight: position == 0 ? .heavy : .semibold, design: index.isMultiple(of: 2) ? .serif : .default))
                            .fontDesign(index.isMultiple(of: 2) ? .serif : nil)
                            .lineLimit(2).minimumScaleFactor(0.75)
                        let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                        if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer(minLength: 8)
                    Plate(url: item.thumbnailUrl, pixels: ArtworkSize.row).frame(width: 46, height: 46)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .padding(.vertical, 10)
                .padding(.horizontal, BrowseMetrics.gutter)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 0.5).padding(.horizontal, BrowseMetrics.gutter)
                }
                .contentShape(Rectangle())
                .premiumCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

/// Glass Gallery: a slab of glass over the shelf's first cover (a small, soft copy: no blur pass
/// runs while scrolling), the shelf in two rows that slide sideways.
private struct GlassSlab: View {
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let tall: Bool
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let side: CGFloat = tall ? 118 : 96
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(ShelfLocalization.title(shelf.title)).font(tall ? .title2.weight(.bold) : .title3.weight(.bold))
                    .foregroundStyle(.white).lineLimit(1).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(shelf.items.count)").font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(.white.opacity(0.18), in: Capsule())
                    .accessibilityLabel("\(shelf.items.count) items")
            }
            .padding(.horizontal, 18)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: [GridItem(.fixed(side + 34), spacing: 12), GridItem(.fixed(side + 34), spacing: 12)], spacing: 12) {
                    ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                        VStack(alignment: .leading, spacing: 5) {
                            Plate(url: item.thumbnailUrl).frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 0.6))
                            Text(item.title).font(.caption.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                        }
                        .frame(width: side, alignment: .leading)
                        .premiumCard(item, id: tall ? "heroCard" : "shelfCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 8, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                    }
                }
                .padding(.horizontal, 18)
            }
        }
        .padding(.vertical, 18)
        .background {
            // The shelf's own covers behind the glass, blurred: you see the pictures through the
            // slab. Small copies, still: the blur is drawn once and only moves with the page.
            ZStack {
                HStack(spacing: 0) {
                    ForEach(Array(shelf.items.prefix(4).enumerated()), id: \.offset) { _, item in
                        Color.clear
                            .overlay { ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 0) }
                            .clipped()
                    }
                }
                .scaleEffect(1.25)
                .saturation(1.25)
                .blur(radius: 22, opaque: true)
                Color.black.opacity(0.3)
            }
            .clipShape(shape)
        }
        .glassSurface(in: shape)
        .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.8))
        .clipShape(shape)
        .padding(.horizontal, BrowseMetrics.gutter)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Heroes

struct PremiumHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        Group {
            switch style {
            case .chapters: ChapterBlock(shelf: shelf, index: 0, width: width, lead: true, onOpen: onOpen, onMenu: onMenu)
            case .typeset: poster
            case .glassGallery: GlassSlab(shelf: shelf, index: 0, width: width, tall: true, onOpen: onOpen, onMenu: onMenu)
            default:
                VStack(alignment: .leading, spacing: 0) {
                    PremiumShelfHeader(style: style, shelf: shelf, index: 0)
                    SpotlightShelfRow(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    /// Typeset's opening: the lead title set as a poster, the cover a plate under it, then the shelf.
    private var poster: some View {
        let first = shelf.items[0]
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(ShelfLocalization.title(shelf.title), color: theme.accentColor)
                Text(first.title)
                    .font(.system(size: 54, weight: .black, design: .serif)).fontDesign(.serif)
                    .lineLimit(3).minimumScaleFactor(0.5)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .bottom, spacing: 12) {
                    Plate(url: first.thumbnailUrl, pixels: ArtworkSize.header).frame(width: inner * 0.36, height: inner * 0.36)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                        if !sub.isEmpty { Text(sub).font(.title3.italic()).foregroundStyle(.secondary).lineLimit(2) }
                        Label("Play", systemImage: "play.fill").font(.subheadline.weight(.bold)).foregroundStyle(theme.accentColor)
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.bottom, 16)
            .contentShape(Rectangle())
            .premiumCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            if shelf.items.count > 1 {
                TypesetBlock(shelf: HomeShelf(title: shelf.title, items: Array(shelf.items.dropFirst()), subtitle: shelf.subtitle),
                             index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

// MARK: - Spotlight

/// Spotlight: the feed's shelves as tabs; the chosen one on a stage, its covers paged under a light,
/// the one under the light named below, then the rest of the shelf as a grid.
struct SpotlightHome: View {
    let shelves: [HomeShelf]
    let width: CGFloat
    let onOpen: (ShelfItem, HomeShelf) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    /// Asks for more of the feed when the tabs near its end.
    let onNearEnd: () -> Void

    @State private var selected = 0
    @State private var centred: Int?
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.effectiveMotion) private var motion

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        let index = min(selected, max(shelves.count - 1, 0))
        VStack(alignment: .leading, spacing: 18) {
            tabs(index)
            if shelves.indices.contains(index) {
                let shelf = shelves[index]
                stage(shelf)
                    .id(shelf.feedKey)
                    .transition(.opacity)
                grid(shelf)
            }
        }
        .animation(motion == .off ? nil : .snappy(duration: 0.3), value: selected)
        .onChange(of: selected) { _, now in
            centred = 0
            if now >= shelves.count - 3 { onNearEnd() }
        }
    }

    private func tabs(_ index: Int) -> some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(shelves.enumerated()), id: \.element.feedKey) { position, shelf in
                        let on = position == index
                        Button {
                            Haptics.shared.play(.select)
                            selected = position
                            withAnimation { reader.scrollTo(shelf.feedKey, anchor: .center) }
                        } label: {
                            Text(ShelfLocalization.title(shelf.title))
                                .font(.subheadline.weight(on ? .bold : .medium))
                                .lineLimit(1)
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .foregroundStyle(on ? Color.white : .primary)
                                .background(on ? theme.accentColor : Color.primary.opacity(0.07), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .id(shelf.feedKey)
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                        .accessibilityIdentifier("spotlight.tab")
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
    }

    private func stage(_ shelf: HomeShelf) -> some View {
        let side = inner * 0.74
        let items = shelf.items
        let current = items.indices.contains(centred ?? 0) ? items[centred ?? 0] : items.first
        return VStack(spacing: 14) {
            ZStack(alignment: .top) {
                // The light: a soft cone over the stage, still.
                RadialGradient(colors: [theme.accentColor.opacity(0.35), .clear], center: .top, startRadius: 10, endRadius: side * 0.9)
                    .frame(height: side + 30)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 18) {
                        ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                            Plate(url: item.thumbnailUrl, pixels: ArtworkSize.header)
                                .frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .shadow(color: .black.opacity(0.3), radius: 14, y: 10)
                                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                    content
                                        .scaleEffect(1 - min(abs(phase.value), 1) * 0.16)
                                        .opacity(1 - min(abs(phase.value), 1) * 0.45)
                                }
                                .premiumCard(item, id: "heroCard", onOpen: { onOpen($0, shelf) }, onMenu: onMenu)
                                .prefetchingCovers(after: position, in: items, ahead: 2, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, (width - side) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centred)
                .scrollClipDisabled()
                .frame(height: side + 24)
                .padding(.top, 18)
            }
            if let current {
                VStack(spacing: 3) {
                    Text(current.title).font(.title3.weight(.bold)).lineLimit(1)
                    let sub = ShelfLocalization.cardSubtitle(current.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, BrowseMetrics.gutter)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func grid(_ shelf: HomeShelf) -> some View {
        let rest = Array(shelf.items.dropFirst(1).prefix(9))
        let side = (inner - 20) / 3
        return VStack(alignment: .leading, spacing: 10) {
            if !rest.isEmpty {
                Text("More in \(ShelfLocalization.title(shelf.title))").font(.headline).padding(.horizontal, BrowseMetrics.gutter)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 10), count: 3), alignment: .leading, spacing: 14) {
                    ForEach(Array(rest.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 5) {
                            Plate(url: item.thumbnailUrl).frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                        }
                        .frame(width: side, alignment: .leading)
                        .premiumCard(item, id: "shelfCard", onOpen: { onOpen($0, shelf) }, onMenu: onMenu)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
    }
}

/// A plain row of covers, for a shelf Spotlight shows outside its stage (Recents).
private struct SpotlightShelfRow: View {
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 6) {
                        Plate(url: item.thumbnailUrl).frame(width: 120, height: 120)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                    }
                    .frame(width: 120, alignment: .leading)
                    .premiumCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}
