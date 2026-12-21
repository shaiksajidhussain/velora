import BitChordCore
import SwiftUI

// A Home layout drawn from a modern music-app concept. Like the others they draw the feed
// HomeScreen loads, in its order, with the same open and menu actions, and follow the theme.
//
// - Flow: a big headline, a search bar with a Radio chip, portrait cards with a Play pill, a
//   Daily Mix panel with a strip of covers, and song rows each with a round play button.

extension HomeStyle {
    static let showcase: [HomeStyle] = []
    var isShowcase: Bool { Self.showcase.contains(self) }
}

private extension View {
    func showcaseCard(_ item: ShelfItem, id: String = "shelfCard", onOpen: @escaping (ShelfItem) -> Void,
                      onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

private struct ShowCover: View {
    let url: String?
    var pixels = ArtworkSize.card
    var corner: CGFloat = 20

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    }
}

/// A white round button with a black glyph.
private struct PlayDisc: View {
    let item: ShelfItem
    var size: CGFloat = 38
    var outlined = false

    var body: some View {
        Image(systemName: item.videoId != nil ? "play.fill" : "arrow.up.right")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(outlined ? Color.primary : .black)
            .frame(width: size, height: size)
            .background(Circle().fill(outlined ? Color.clear : Color.white.opacity(0.94)))
            .overlay(Circle().strokeBorder(Color.primary.opacity(outlined ? 0.4 : 0), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

/// The search bar: a tap opens Search.
private struct SearchPill: View {
    var chip: (symbol: String, title: String, action: () -> Void)?
    let open: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.subheadline.weight(.semibold)).accessibilityHidden(true)
            Text("Search songs, artists & albums").font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 4)
            if let chip {
                Button(action: chip.action) {
                    Label(chip.title, systemImage: chip.symbol).font(.inter(12, .medium, relativeTo: .caption))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(LinearGradient(colors: [.orange.opacity(0.9), .purple.opacity(0.9)], startPoint: .leading, endPoint: .trailing)))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 16).padding(.trailing, chip == nil ? 16 : 6).padding(.vertical, 8)
        .frame(height: 50)
        .background(Capsule().fill(Color.primary.opacity(0.08)))
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.6))
        .contentShape(Capsule())
        .onTapGesture(perform: open)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Search")
    }
}

// MARK: - Headings

struct ShowcaseShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        Text(title)
            .font(.inter(20, .medium, relativeTo: .body))
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 6)
            .padding(.bottom, 12)
    }
}

// MARK: - Shelves

struct ShowcaseShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        flowBody
    }

    private var flowBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isMix || shelf.isMostlySongs { ShowcaseShelfHeader(style: style, shelf: shelf) }
            if shelf.isMostlySongs {
                songRows
            } else if isMix {
                mixPanel
            } else if index % 2 == 0 {
                portraits
            } else {
                covers
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private var isMix: Bool {
        let t = shelf.title.lowercased()
        return t.contains("mix") || t.contains("made for") || t.contains("for you")
    }

    private func run<Card: View>(spacing: CGFloat = 14, @ViewBuilder _ card: @escaping (Int, ShelfItem) -> Card) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }

    /// Rounded covers with a play mark in the corner.
    private var covers: some View {
        run { _, item in
            VStack(alignment: .leading, spacing: 8) {
                ShowCover(url: item.thumbnailUrl, corner: 24).frame(width: 150, height: 150)
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: item.videoId != nil ? "play.fill" : "arrow.up.right")
                            .font(.caption.weight(.bold)).foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 3)
                            .padding(12).accessibilityHidden(true)
                    }
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                    let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                    if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.horizontal, 4)
            }
            .frame(width: 150, alignment: .leading)
            .showcaseCard(item, onOpen: onOpen, onMenu: onMenu)
        }
    }

    /// Flow's portrait cards: the picture, a name, and a Play pill.
    private var portraits: some View {
        run(spacing: 12) { _, item in
            ShowCover(url: item.thumbnailUrl, pixels: ArtworkSize.header, corner: 26)
                .frame(width: 168, height: 232)
                .overlay(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.inter(15, .semibold, relativeTo: .subheadline)).foregroundStyle(.white).lineLimit(1)
                        let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                        if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.white.opacity(0.8)).lineLimit(1) }
                        if item.videoId != nil {
                            Text("Play")
                                .font(.inter(13, .semibold, relativeTo: .footnote)).foregroundStyle(.black)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(Capsule().fill(.white.opacity(0.95)))
                                .padding(.top, 8)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .top, endPoint: .bottom)
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 26, bottomTrailingRadius: 26)))
                }
                .showcaseCard(item, onOpen: onOpen, onMenu: onMenu)
        }
    }

    /// Flow's Daily Mix: a panel with the shelf's name, a play disc and four covers in a strip.
    private var mixPanel: some View {
        let items = Array(shelf.items.prefix(4))
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ShelfLocalization.title(shelf.title)).font(.inter(24, .semibold, relativeTo: .body)).lineLimit(2)
                    if !shelf.subtitle.isEmpty {
                        Text(ShelfLocalization.subtitle(shelf.subtitle)).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if let first = items.first {
                    PlayDisc(item: first, size: 44, outlined: true)
                        .contentShape(Circle())
                        .showcaseCard(first, id: "mixPlay", onOpen: onOpen, onMenu: onMenu)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(shelf.items.enumerated()), id: \.offset) { _, item in
                        ShowCover(url: item.thumbnailUrl, corner: 14)
                            .frame(width: 118, height: 144)
                            .showcaseCard(item, onOpen: onOpen, onMenu: onMenu)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)
        }
        .padding(16)
        .background(shape.fill(Color.primary.opacity(0.07)))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.8))
        .padding(.horizontal, BrowseMetrics.gutter)
    }

    /// Flow's song rows: each on a rounded surface with a round play button.
    private var songRows: some View {
        let pages = stride(from: 0, to: shelf.items.count, by: 4).map { Array(shelf.items[$0..<min($0 + 4, shelf.items.count)]) }
        let pageWidth = width - BrowseMetrics.gutter * 2 - (pages.count > 1 ? 28 : 0)
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
                    VStack(spacing: 10) {
                        ForEach(Array(page.enumerated()), id: \.offset) { _, item in songRow(item) }
                    }
                    .frame(width: pageWidth)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }

    private func songRow(_ item: ShelfItem) -> some View {
        HStack(spacing: 12) {
            ShowCover(url: item.thumbnailUrl, pixels: ArtworkSize.row, corner: 14).frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            PlayDisc(item: item, size: 38, outlined: true)
        }
        .padding(.vertical, 8).padding(.leading, 8).padding(.trailing, 14)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.primary.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .showcaseCard(item, onOpen: onOpen, onMenu: onMenu)
    }
}

// MARK: - Heroes

struct ShowcaseHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            flowOpening
            if let rest = remainder {
                ShowcaseShelfRow(style: style, shelf: rest, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    private var remainder: HomeShelf? {
        return shelf.items.isEmpty ? nil : shelf
    }

    // MARK: Flow

    private var flowOpening: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your music · Your flow").font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                .padding(.horizontal, BrowseMetrics.gutter + 2)
            Text("Listen to what moves you").font(.inter(38, .semibold, relativeTo: .body)).lineSpacing(-2)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrowseMetrics.gutter + 2).padding(.top, 6).padding(.bottom, 18)
            SearchPill(chip: ("dot.radiowaves.left.and.right", "Radio", { model.router.select(.radio) }),
                       open: { model.router.select(.search) })
                .padding(.horizontal, BrowseMetrics.gutter).padding(.bottom, 24)
        }
    }
}
