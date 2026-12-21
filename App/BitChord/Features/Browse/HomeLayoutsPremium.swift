import BitChordCore
import InnerTube
import SwiftUI

// The premium Home layout. Like the others they draw the feed HomeScreen loads, in its order,
// with the same open and menu actions, and follow the theme. Each changes how Home is moved
// through, not only how it looks; nothing here moves by itself.
//
// - Spotlight: one shelf at a time. Tabs switch shelves; the covers page under a light on a stage.

extension HomeStyle {
    /// The premium layout, drawn by this file.
    var isPremium: Bool {
        switch self {
        case .spotlight: true
        default: false
        }
    }

    /// Spotlight draws the whole feed itself: its tabs need every shelf.
    var drawsWholeFeed: Bool { self == .spotlight }

    /// No layout settles the page on a shelf's opening any more; every one scrolls freely.
    var snapsToShelves: Bool { false }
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

/// The settling the page can do; free scrolling everywhere.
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
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.inter(20, .semibold, relativeTo: .title3)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary) }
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
            default:
                VStack(alignment: .leading, spacing: 0) {
                    PremiumShelfHeader(style: style, shelf: shelf, index: 0)
                    SpotlightShelfRow(items: shelf.items, onOpen: onOpen, onMenu: onMenu)
                }
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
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
        .animation(motion == .off ? nil : Motion.ease, value: selected)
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
                    Text(current.title).font(.inter(20, .semibold, relativeTo: .title3)).lineLimit(1)
                    let sub = ShelfLocalization.cardSubtitle(current.subtitle)
                    if !sub.isEmpty { Text(sub).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).lineLimit(1) }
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
                Text("More in \(ShelfLocalization.title(shelf.title))").font(.inter(17, .medium, relativeTo: .body)).padding(.horizontal, BrowseMetrics.gutter)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 10), count: 3), alignment: .leading, spacing: 14) {
                    ForEach(Array(rest.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 5) {
                            Plate(url: item.thumbnailUrl).frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text(item.title).font(.inter(12, .medium, relativeTo: .caption)).lineLimit(1)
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
                        Text(item.title).font(.inter(12, .medium, relativeTo: .caption)).lineLimit(1)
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
