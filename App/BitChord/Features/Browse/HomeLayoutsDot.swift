import BitChordCore
import InnerTube
import SwiftUI

// Dot Matrix Home: a paged hero, three doors (Liked, Downloads, Jam), the song that is on and a row
// of recently played covers, in grey with one red accent.

extension EnvironmentValues {
    /// The feed's Recents shelf, for the Dot Matrix opening to draw as its own row.
    @Entry var homeRecentShelf: HomeShelf?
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

/// The category row in the mood chips' place: For You and the moods filter the feed, the rest open
/// their own page.
struct DotHomeChips: View {
    let moods: [MoodGenre]
    let selected: MoodGenre?
    let onPick: (MoodGenre) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("For You", on: selected == nil) { if let selected { onPick(selected) } }
                ForEach(moods) { mood in
                    chip(LocalizedStringKey(mood.title), on: mood == selected) { onPick(mood) }
                        .accessibilityIdentifier("home.mood.\(mood.title)")
                }
                chip("Mixes") { model.router.select(.radio) }
                chip("Artists") { library("Artists") }
                chip("Albums") { library("Albums") }
                chip("Genres") { model.router.select(.explore) }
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
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .foregroundStyle(on ? Color(uiColor: .systemBackground) : Color.primary)
                .background(Capsule().fill(on ? Color.primary : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The opening. `shelf` feeds the hero, five pages of it.
struct DotHomeOpening: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    static let heroCount = 5

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.homeLikedShelf) private var liked
    @Environment(\.homeRecentShelf) private var recents
    @State private var page: Int? = 0
    @State private var downloads: Int?

    private var inner: CGFloat { max(width - BrowseMetrics.gutter * 2, 200) }
    private var heroes: [ShelfItem] { Array(shelf.items.prefix(Self.heroCount)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            hero
            tiles
            DotNowPlayingCard()
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .task { downloads = model.downloadLibrary.songs(includeImported: false).count }
        if let recents, !recents.items.isEmpty {
            recentRow(recents)
        }
    }

    // MARK: Hero

    private var hero: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(Array(heroes.enumerated()), id: \.offset) { index, item in
                    heroPage(item).frame(width: inner).id(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .bottom) {
            HStack(spacing: 8) {
                ForEach(heroes.indices, id: \.self) { index in
                    Circle().fill(index == (page ?? 0) ? theme.accentColor : .white.opacity(0.3)).frame(width: 6, height: 6)
                }
            }
            .padding(.bottom, 10)
            .accessibilityHidden(true)
        }
    }

    private func heroPage(_ item: ShelfItem) -> some View {
        LineCover(line: .dot, url: item.thumbnailUrl, corner: 0, pixels: ArtworkSize.header)
            .overlay {
                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        DotTitle(text: item.title, height: 24)
                        Text(item.subtitle).font(.footnote).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Button { onOpen(item) } label: {
                        Image(systemName: "play.fill").font(.title3).foregroundStyle(.black)
                            .frame(width: 52, height: 52)
                            .background(Circle().fill(.white))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play \(item.title)")
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            .contentShape(Rectangle())
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("heroCard")
    }

    // MARK: Tiles

    private var tiles: some View {
        let party = model.listenTogether.state
        // The liked shelf stops at twenty, so a full one only says "at least".
        let likedCount = liked.map { $0.items.count >= 20 ? "20+" : "\($0.items.count)" }
        return HStack(spacing: 10) {
            tile("heart", "Liked Songs", detail: Text(verbatim: likedCount ?? " ")) {
                model.router.open(AppRoute.browse(YTMusicRepository.likedMusicBrowseId))
            }
            tile("arrow.down.to.line", "Downloads", detail: Text(verbatim: downloads.map(String.init) ?? " ")) {
                model.router.open(.downloads)
            }
            tile("person.2", "Jam", live: party.inParty,
                 detail: party.inParty ? Text("\(party.members.count) online") : Text("Listen together")) {
                model.router.open(.listenTogether)
            }
        }
    }

    private func tile(_ symbol: String, _ title: LocalizedStringKey, live: Bool = false, detail: Text,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: symbol).font(.system(size: 22, weight: .light))
                Spacer(minLength: 8)
                Text(title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                if live {
                    Text("Live").font(.caption2.weight(.bold)).foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 6).background(Capsule().fill(theme.accentColor))
                }
                detail.font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
            .lineSurface(.dot, radius: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: Recently played

    private func recentRow(_ recents: HomeShelf) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                DotText(text: "RECENTLY PLAYED", height: 16).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { model.router.open(.history) } label: {
                    HStack(spacing: 4) {
                        Text("View All")
                        Image(systemName: "chevron.right")
                    }
                    .font(.footnote.weight(.semibold))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(Array(recents.items.prefix(20).enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            LineCover(line: .dot, url: item.thumbnailUrl, corner: 16).frame(width: 112, height: 112)
                            Text(item.title).font(.footnote.weight(.semibold)).lineLimit(1)
                            Text(item.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: 112)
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
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }
}

/// The song that is on. Its own view, so the running position redraws only this card.
private struct DotNowPlayingCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let player = model.player
        if let song = player.currentSong {
            let duration = max(player.duration, 0)
            let fraction = duration > 0 ? min(player.position / duration, 1) : 0
            HStack(spacing: 14) {
                LineCover(line: .dot, url: song.thumbnailUrl, corner: 14).frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 6) {
                    DotTitle(text: song.title, height: 15)
                    HStack(alignment: .bottom) {
                        Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 6)
                        levels(playing: player.isPlaying && !reduceMotion)
                    }
                    progress(fraction)
                }
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.playWhenReady ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 52, height: 52)
                        .overlay {
                            Circle().strokeBorder(Color.primary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.1, 6]))
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(player.controlsLocked)
                .accessibilityLabel(player.playWhenReady ? "Pause" : "Play")
            }
            .padding(14)
            .lineSurface(.dot, radius: 22)
            .contentShape(Rectangle())
            .onTapGesture { model.router.nowPlaying.open() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("home.dot.nowPlaying")
        }
    }

    /// Seven columns of dots that move while the song does.
    private func levels(playing: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 0.2, paused: !playing)) { context in
            let tick = context.date.timeIntervalSinceReferenceDate * 5
            Canvas { canvas, size in
                for column in 0..<7 {
                    let dots = 1 + Int(abs(sin(tick * 0.7 + Double(column) * 1.9)) * 4)
                    for row in 0..<dots {
                        canvas.fill(Path(ellipseIn: CGRect(x: CGFloat(column) * 6, y: size.height - CGFloat(row + 1) * 5, width: 3, height: 3)),
                                    with: .color(theme.accentColor))
                    }
                }
            }
            .frame(width: 39, height: 25)
        }
        .accessibilityHidden(true)
    }

    private func progress(_ fraction: Double) -> some View {
        Canvas { canvas, size in
            let count = max(Int(size.width / 8), 2)
            let knob = Int((Double(count - 1) * fraction).rounded())
            for index in 0..<count {
                let side: CGFloat = index == knob ? 9 : 4
                let x = CGFloat(index) * (size.width - 9) / CGFloat(count - 1) + (9 - side) / 2
                canvas.fill(Path(ellipseIn: CGRect(x: x, y: (size.height - side) / 2, width: side, height: side)),
                            with: .color(.primary.opacity(index <= knob ? 1 : 0.35)))
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}
