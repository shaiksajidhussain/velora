import BitChordCore
import InnerTube
import SwiftUI

// Dot Matrix Home: a wide mix card, three doors, Now Playing, Recently Played and the lead shelf, on black
// with one red accent.

extension EnvironmentValues {
    /// The feed's Recents shelf, for the Dot Matrix opening to draw as its own row.
    @Entry var homeRecentShelf: HomeShelf?
    /// Reel puts Recents straight under the hero posters, ahead of the first shelf.
    @Entry var homeReelRecents: HomeShelf?
    /// The feed's daily mixes, for the Dot Matrix hero.
    @Entry var homeMixShelf: HomeShelf?
}

/// The dot lettering where it can spell the words and stays readable, plain bold type otherwise.
private struct DotTitle: View {
    let text: String
    var height: CGFloat

    var body: some View {
        if DotText.canDraw(text), text.count <= 18 {
            DotText(text: text, height: height)
        } else {
            Text(text).font(.system(size: height * 1.15, weight: .bold)).lineLimit(1)
                .accessibilityLabel(text)
        }
    }
}

/// The category row in the mood chips' place: Home and the moods filter the feed, the rest open
/// their own page.
struct DotHomeChips: View {
    let moods: [MoodGenre]
    let selected: MoodGenre?
    let onPick: (MoodGenre) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip("Home", on: selected == nil) { if let selected { onPick(selected) } }
                chip("For You") { model.router.select(.explore) }
                chip("Mixes") { model.router.select(.radio) }
                chip("Artists") { library("Artists") }
                chip("Albums") { library("Albums") }
                ForEach(moods) { mood in
                    chip(LocalizedStringKey(mood.title), on: mood == selected) { onPick(mood) }
                        .accessibilityIdentifier("home.mood.\(mood.title)")
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .padding(.vertical, 8)
    }

    private func library(_ shelf: String) {
        guard model.accounts.isSignedIn else { return model.router.select(.library) }
        model.router.open(.libraryShowAll(browseId: LibraryShelves.keyPrefix + shelf, title: localizedLibraryShelfTitle(shelf)))
    }

    private func chip(_ title: LocalizedStringKey, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.inter(15, .medium, relativeTo: .subheadline))
                .padding(.horizontal, 15)
                .frame(minHeight: 34)
                .foregroundStyle(on ? theme.onAccent : Color.primary)
                .background(Capsule().fill(on ? theme.accentColor : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The little red level meter beside the wordmark.
struct DotLevels: View {
    var color: Color

    var body: some View {
        Canvas { canvas, _ in
            for (column, dots) in [1, 2, 4, 2, 3, 1].enumerated() {
                for row in 0..<dots {
                    canvas.fill(Path(ellipseIn: CGRect(x: CGFloat(column) * 4, y: 13 - CGFloat(row) * 4, width: 2.6, height: 2.6)),
                                with: .color(color))
                }
            }
        }
        .frame(width: 23, height: 16)
        .accessibilityHidden(true)
    }
}

/// The opening: a wide card paging through the daily mixes, the library doors, what is playing, then
/// Recently Played and the lead shelf as rows of covers.
struct DotHomeOpening: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    static let heroCount = 4

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.homeLikedShelf) private var liked
    @Environment(\.homeRecentShelf) private var recents
    @Environment(\.homeMixShelf) private var mixes
    @State private var downloads: Int?
    @State private var page: Int?

    private var inner: CGFloat { max(width - BrowseMetrics.gutter * 2, 200) }
    /// The daily mixes where the feed has them; otherwise the lead shelf opens the page.
    private var heroes: [ShelfItem] { Array((mixes ?? shelf).items.prefix(Self.heroCount)) }
    private var covers: [ShelfItem] { mixes == nil ? Array(shelf.items.dropFirst(Self.heroCount)) : shelf.items }
    private var library: LibraryPage? { CollectionsStore.shared(for: model).library.value }

    var body: some View {
        VStack(spacing: 10) {
            hero
            if heroes.count > 1 { pageDots }
            libraryDoors
            if let song = model.player.currentSong { DotNowPlaying(song: song) }
            jam
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 4)
        .padding(.bottom, 22)
        .task {
            downloads = model.downloadLibrary.songs(includeImported: false).count
            await CollectionsStore.shared(for: model).loadLibraryIfNeeded()
        }
        if let recents, !recents.items.isEmpty {
            recentRow(recents.items)
        }
        if !covers.isEmpty {
            coverRow(Text(verbatim: ShelfLocalization.title(shelf.title)), title: ShelfLocalization.title(shelf.title),
                     items: covers, more: shelf.moreBrowseId.map { id in
                         { model.router.open(.libraryShowAll(browseId: id, title: ShelfLocalization.title(shelf.title))) }
                     })
        }
    }

    // MARK: Hero

    private var hero: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(Array(heroes.enumerated()), id: \.offset) { index, item in
                    heroPage(item).frame(width: inner, height: 170).id(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .frame(width: inner, height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<heroes.count, id: \.self) { index in
                Circle().fill(index == (page ?? 0) ? theme.accentColor : Color.primary.opacity(0.3))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    private func heroPage(_ item: ShelfItem) -> some View {
        LineCover(line: .dot, url: item.thumbnailUrl, corner: 0, pixels: ArtworkSize.header)
            .frame(width: inner, height: 170)
            .clipped()
            .overlay {
                LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        DotTitle(text: item.title, height: 22)
                        Text(item.subtitle).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Button { onOpen(item) } label: {
                        Image(systemName: "play.fill").font(.body).foregroundStyle(.black)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(.white))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play \(item.title)")
                }
                .foregroundStyle(.white)
                .padding(16)
            }
            .contentShape(Rectangle())
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("heroCard")
    }

    // MARK: Doors

    private var libraryDoors: some View {
        // The account's library once it has loaded; until then the feed's first twenty liked songs.
        let likedCount: String? = if let library, !library.likedSongs.isEmpty {
            "\(library.likedSongs.count)" + (library.likedContinuation == nil ? "" : "+")
        } else {
            liked.map { $0.items.count >= 20 ? "20+" : "\($0.items.count)" }
        }
        let playlists = library?.shelves.first { $0.title == "Playlists" }?.items.count
        return HStack(spacing: 10) {
            door(.dots("♡"), "Liked Songs", detail: likedCount.map { Text(verbatim: $0) }) {
                model.router.open(AppRoute.browse(YTMusicRepository.likedMusicBrowseId))
            }
            door(.symbol("arrow.down.to.line"), "Downloads", detail: downloads.map { Text(verbatim: "\($0)") }) {
                model.router.open(.downloads)
            }
            door(.symbol("list.bullet"), "Playlists", detail: playlists.map { Text(verbatim: "\($0)") }) {
                guard model.accounts.isSignedIn else { return model.router.select(.library) }
                model.router.open(.libraryShowAll(browseId: LibraryShelves.keyPrefix + "Playlists",
                                                  title: localizedLibraryShelfTitle("Playlists")))
            }
        }
        .frame(height: 90)
    }

    /// Only while there is a Jam to go back to.
    @ViewBuilder
    private var jam: some View {
        let party = model.listenTogether.state
        if party.inParty {
            Button { model.router.open(.listenTogether) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2")
                    Text("Jam").font(.inter(15, .medium, relativeTo: .subheadline))
                    Circle().fill(theme.accentColor).frame(width: 7, height: 7)
                    Spacer()
                    Text("\(party.members.count) online").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                }
                .padding(14)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.24), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private enum DoorIcon {
        case dots(String), symbol(String)
    }

    private func door(_ icon: DoorIcon, _ title: LocalizedStringKey, detail: Text? = nil,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Group {
                    switch icon {
                    case .dots(let glyph): DotText(text: glyph, height: 24)
                    case .symbol(let name): Image(systemName: name).font(.system(size: 22, weight: .light))
                    }
                }
                .frame(height: 28, alignment: .leading)
                Spacer(minLength: 0)
                Text(title).font(.inter(13, .medium, relativeTo: .footnote)).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.75)
                if let detail { detail.font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75) }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(theme.elevatedColor.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.24), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: Rows

    private func heading(_ text: Text, title: String, action: String? = nil, more: (() -> Void)?) -> some View {
        Button { more?() } label: {
            HStack {
                if DotText.canDraw(title), title.count <= 26 {
                    DotText(text: title, height: 18)
                } else {
                    text.font(.title3.weight(.bold)).lineLimit(1)
                }
                Spacer(minLength: 8)
                if more != nil {
                    if let action { Text(LocalizedStringKey(action)).font(.inter(13, .regular, relativeTo: .footnote)).fixedSize() }
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(more != nil)
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, BrowseMetrics.gutter)
    }

    /// Three wide covers to a screen, more to the side.
    private func recentRow(_ items: [ShelfItem]) -> some View {
        let card = ((inner - 20) / 3).rounded(.down)
        return VStack(alignment: .leading, spacing: 12) {
            heading(Text("Recently Played"), title: String(localized: "Recently Played"), action: "View All") {
                model.router.open(.history)
            }
            cards(items, width: card, height: (card * 0.76).rounded())
        }
        .padding(.bottom, 22)
    }

    private func coverRow(_ text: Text, title: String, items: [ShelfItem], more: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            heading(text, title: title, more: more)
            cards(items, width: 104, height: 104)
        }
        .padding(.bottom, 22)
    }

    private func cards(_ items: [ShelfItem], width: CGFloat, height: CGFloat) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 10) {
                ForEach(Array(items.prefix(20).enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 4) {
                        LineCover(line: .dot, url: item.thumbnailUrl, corner: 14)
                            .frame(width: width, height: height)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
                        Text(item.title).font(.inter(13, .medium, relativeTo: .footnote)).lineLimit(1)
                        Text(item.subtitle).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(width: width)
                    .contentShape(Rectangle())
                    .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("shelfCard")
                }
            }
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
    }
}

/// The song in the player: its cover, its name in dots, a round key and how far it has got.
private struct DotNowPlaying: View {
    let song: Song

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let player = model.player
        HStack(spacing: 14) {
            LineCover(line: .dot, url: song.thumbnailUrl, corner: 12)
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Now Playing").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                        DotTitle(text: song.title, height: 15)
                        Text(song.artist).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Button {
                        Haptics.shared.play(player.playWhenReady ? .pause : .resume)
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.playWhenReady ? "pause.fill" : "play.fill")
                            .font(.body)
                            .foregroundStyle(theme.onAccent)
                            .frame(width: 46, height: 46)
                            .background(Circle().fill(theme.accentColor))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(player.playWhenReady ? "Pause" : "Play")
                    .accessibilityIdentifier("home.nowPlaying.playPause")
                }
                DotProgress()
            }
        }
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.2))
        .contentShape(Rectangle())
        .onTapGesture { model.router.nowPlaying.open() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.nowPlaying")
        .accessibilityAction(named: "Open player") { model.router.nowPlaying.open() }
    }
}

/// A row of small squares, red as far as the song has played. Its own view, so the position only
/// redraws this.
private struct DotProgress: View {
    @Environment(PlayerController.self) private var player
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let duration = player.duration
        let fraction = duration > 0 ? min(max(player.position / duration, 0), 1) : 0
        Canvas { context, size in
            let count = Int((size.width + 4) / 9)
            for index in 0..<count {
                let played = Double(index) < fraction * Double(count)
                context.fill(Path(CGRect(x: CGFloat(index) * 9, y: 0, width: 5, height: 5)),
                             with: .color(played ? theme.accentColor : .primary.opacity(0.28)))
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}
