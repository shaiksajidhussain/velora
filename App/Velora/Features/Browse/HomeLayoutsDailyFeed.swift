import VeloraCore
import PlaybackQueue
import SwiftUI

// Daily Feed: the opening as pages of nine square tiles with the title on the cover, then each shelf
// in the form that suits what it holds — songs four to a column with Play all, videos wide, a lone
// release as a feature card, mixes large, everything else as squares.

extension HomeStyle {
    var isDailyFeed: Bool { self == .dailyFeed }
}

private extension View {
    func feedCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, sideways: id != "heroCard", onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given.
private struct FeedCover: View {
    let url: String?
    var pixels = ArtworkSize.card
    var body: some View {
        Color.clear.overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }.clipped()
    }
}

// MARK: - Opening

/// Up to four swiped pages of nine tiles.
struct DailyFeedHero: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @State private var page: Int?
    @Environment(\.appearanceTheme) private var theme

    private var pages: [[ShelfItem]] {
        let items = Array(shelf.items.prefix(36))
        return stride(from: 0, to: items.count, by: 9).map { Array(items[$0..<min($0 + 9, items.count)]) }
    }

    var body: some View {
        let gap: CGFloat = 8
        let side = max(floor((width - BrowseMetrics.gutter * 2 - gap * 2) / 3), 1)
        let columns = Array(repeating: GridItem(.fixed(side), spacing: gap), count: 3)
        let pages = pages
        VStack(alignment: .leading, spacing: 10) {
            DailyFeedHeader(shelf: shelf)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(pages.indices, id: \.self) { index in
                        LazyVGrid(columns: columns, spacing: gap) {
                            ForEach(Array(pages[index].enumerated()), id: \.offset) { _, item in
                                tile(item, side: side)
                            }
                        }
                        .frame(width: width)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            if pages.count > 1 {
                HStack(spacing: 8) {
                    ForEach(pages.indices, id: \.self) { index in
                        Circle()
                            .fill(index == (page ?? 0) ? theme.accentColor : Color.primary.opacity(0.22))
                            .frame(width: 7, height: 7)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func tile(_ item: ShelfItem, side: CGFloat) -> some View {
        FeedCover(url: item.thumbnailUrl)
            .frame(width: side, height: side)
            .overlay(alignment: .bottomLeading) {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
                    Text(item.title)
                        .font(.inter(12, .semibold, relativeTo: .caption))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .feedCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
    }
}

// MARK: - Headings

/// The shelf's grey line over its bold title, with room for Play all.
private struct DailyFeedHeader: View {
    let shelf: HomeShelf
    var playAll: (() -> Void)?

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if !shelf.subtitle.isEmpty {
                    Text(shelf.subtitle.uppercased())
                        .font(.inter(12, .regular, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(ShelfLocalization.title(shelf.title))
                    .font(.inter(22, .semibold, relativeTo: .title2))
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let playAll {
                Button(action: playAll) {
                    Text("Play all")
                        .font(.inter(13, .medium, relativeTo: .footnote))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.25)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dailyFeed.playAll")
            }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
    }
}

// MARK: - Shelves

struct DailyFeedShelfRow: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(PlayerController.self) private var player: PlayerController?

    enum Form { case songs, videos, feature, large, squares }

    /// What the shelf holds decides how it is drawn.
    static func form(of shelf: HomeShelf) -> Form {
        let title = shelf.title.lowercased()
        if title.contains("video") { return .videos }
        if shelf.items.count == 1 { return .feature }
        if shelf.items.count >= 4, shelf.items.filter({ $0.videoId != nil }).count * 4 >= shelf.items.count * 3 {
            return .songs
        }
        if title.contains("mix") || title.contains("discover") { return .large }
        return .squares
    }

    var body: some View {
        let form = Self.form(of: shelf)
        let songs = form == .songs || form == .videos ? shelf.items.compactMap(\.shelfSong) : []
        VStack(alignment: .leading, spacing: 12) {
            if !shelf.title.isEmpty {
                DailyFeedHeader(shelf: shelf, playAll: songs.isEmpty || player == nil || shelf.title.caseInsensitiveCompare(HomeScreen.recentsTitle) == .orderedSame ? nil : {
                    player?.play(songs, startAt: 0, source: QueueSource(title: shelf.title, type: .home))
                })
            }
            switch form {
            case .songs: columns
            case .videos: run { videoCard($0) }
            case .feature: if let item = shelf.items.first { featureCard(item) }
            case .large: run { squareCard($0, side: min(width * 0.82, 360)) }
            case .squares: run { squareCard($0, side: 164) }
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func run<Card: View>(@ViewBuilder card: @escaping (ShelfItem) -> Card) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    card(item)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 5, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private var columns: some View {
        let columnWidth = max(width - BrowseMetrics.gutter * 2 - 28, 1)
        let groups = stride(from: 0, to: shelf.items.count, by: 4).map {
            Array(shelf.items[$0..<min($0 + 4, shelf.items.count)])
        }
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(groups.indices, id: \.self) { index in
                    VStack(spacing: 10) {
                        ForEach(Array(groups[index].enumerated()), id: \.offset) { _, item in
                            songRow(item)
                        }
                    }
                    .frame(width: columnWidth, alignment: .top)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private func songRow(_ item: ShelfItem) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 12) {
                FeedCover(url: item.thumbnailUrl, pixels: ArtworkSize.row)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                    Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .feedCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
            if let onMenu {
                Button { onMenu(item) } label: {
                    Image(systemName: AppSymbol.more)
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.more)
            }
        }
    }

    private func caption(_ item: ShelfItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
            let sub = ShelfLocalization.cardSubtitle(item.subtitle)
            if !sub.isEmpty { Text(sub).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).lineLimit(1) }
        }
    }

    private func videoCard(_ item: ShelfItem) -> some View {
        let cardWidth = min(width * 0.84, 420)
        return VStack(alignment: .leading, spacing: 8) {
            FeedCover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
                .frame(width: cardWidth, height: cardWidth * 9 / 16)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            caption(item)
        }
        .frame(width: cardWidth, alignment: .leading)
        .feedCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
    }

    private func squareCard(_ item: ShelfItem, side: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FeedCover(url: item.thumbnailUrl, pixels: side > 200 ? ArtworkSize.header : ArtworkSize.card)
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            caption(item)
        }
        .frame(width: side, alignment: .leading)
        .feedCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
    }

    private func featureCard(_ item: ShelfItem) -> some View {
        let cardWidth = max(width - BrowseMetrics.gutter * 2, 1)
        let artWidth = floor(cardWidth * 0.44)
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(item.title).font(.inter(17, .medium, relativeTo: .body)).lineLimit(3)
                Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 0)
                Image(systemName: AppSymbol.play)
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(Color.primary.opacity(0.12), in: Circle())
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            FeedCover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
                .frame(width: artWidth, height: artWidth)
        }
        .frame(width: cardWidth, height: artWidth)
        .background(Color.primary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .feedCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
        .padding(.horizontal, BrowseMetrics.gutter)
    }
}
