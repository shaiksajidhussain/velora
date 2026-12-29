import VeloraCore
import InnerTube
import PlaybackQueue
import SwiftUI

/// Home (ports ui/screens/HomeScreen.kt and how MainActivity.kt places it on the Home tab).
///
/// Top to bottom: the mood chips (no page heading: the bar carries VELORA's mark alone), the
/// sign-in banner when signed out, then YouTube Music's shelves. "Recents" leads when signed
/// in, as a sideways row of four-track columns or big cards (toggled in its heading); otherwise the first
/// shelf is the big-card hero; every other shelf is a row of square cards. More shelves load as
/// the end nears, and pulling down refreshes in place.
///
/// Tapping a song card plays it as a one-off (MainActivity's `playRadio`: it plays, the listener's
/// queue follows, AutoPlay carries on); tapping any other card opens its page. Holding a card opens
/// the song or album/playlist menu (none for artists). There is no toolbar of its own: the shared
/// top bar is the only chrome.
struct HomeScreen: View {
    @Environment(PlayerController.self) private var player: PlayerController?
    @State private var topPicks = TopPicksModel()
    /// The Top Picks card whose queue is being fetched.
    @State private var startingPick: String?
    @State private var pickFailed = false
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @State private var feed = HomeFeedModel()
    @State private var mood = HomeMoodModel()
    /// The shelves on screen (by `feedKey`), so paging only runs while the tail is in view.
    @State private var onScreen: Set<String> = []
    @State private var editingHome = false
    /// The covers of this year's most played songs: they make the yearly rewrap card in the hero.
    @State private var rewrapCovers: [String] = []
    /// Two of the listener's own songs the hero brings back: the one on repeat this month, and a favourite of the year not heard lately.
    @State private var discoveries: [ReelEntry.Discover] = []
    @State private var onRepeatSong: Song?
    @State private var rotationSong: Song?
    /// Which card leads the Reel hero: picked once each time Home opens, so the first poster isn't the same every day.
    @AppStorage(TopPicksLook.key) private var picksLook = TopPicksLook.auto
    @State private var heroTurn = Int.random(in: 0..<1000)
    /// The logo's entrance: large in the middle while the feed loads, then gliding up to the header.
    /// Where the header's logo sits on screen: the entrance glides to it.
    /// The Home layout (presentation only; the feed and its actions are the same in all ten).
    private var appearance: AppearanceStore { .shared }

    var body: some View {
        let state = feed.state
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if appearance.homeStyle.line == .dot, !appearance.homeStudio.enabled {
                        DotHomeChips(moods: mood.moods, selected: mood.selected) { mood.toggle($0, catalog: model.repository) }
                    } else if !mood.moods.isEmpty, !(appearance.homeStyle.isReel && mood.selected == nil) {
                        // Reel puts them under its hero.
                        HomeMoodChips(moods: mood.moods, selected: mood.selected) {
                            mood.toggle($0, catalog: model.repository)
                        }
                    }
                    if !model.accounts.isSignedIn {
                        SignInBanner { model.router.present(.googleSignIn) }
                            .padding(.bottom, 8)
                    }
                    // Each state gets a container of its own. The shell's version switched states
                    // inside one LazyVStack, skeletons as `ForEach(0..<4, id: \.self)` and shelves as
                    // `ForEach(…, id: \.offset)`: the same ids, so the lazy stack kept the skeleton
                    // rows it already had and Home stayed on its skeleton over a loaded feed.
                    if let picked = mood.selected {
                        moodFeed(width: proxy.size.width)
                            .id(picked.id)
                    } else {
                        switch state {
                        case .loading:
                            // The shelves' own shape, shimmering, while the first page loads.
                            FeedSkeleton(width: proxy.size.width)
                                .transition(.opacity)
                        case .error(let message):
                            BrowseMessage(message: message, actionTitle: L10n.retry) { reload() }
                            // The feed needs a connection; what's already on the device doesn't.
                            Button(DownloadsText.offlineBackup) { model.router.open(.offlineBackup) }
                                .buttonStyle(.borderedProminent)
                                .buttonBorderShape(.capsule)
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("home.offlineBackup")
                        case .success(let shelves):
                            // The concept and terminal layouts open with something of their own.
                            if model.accounts.isSignedIn, !allPicks.isEmpty, !appearance.homeStyle.isConcept, !appearance.homeStyle.isShowcase, !appearance.homeStyle.isTerminal, appearance.homeStyle.line == nil, appearance.homeStyle != .compactDaily, !appearance.homeStyle.isDailyFeed, !appearance.homeStyle.isReel {
                                TopPicksRow(picks: allPicks, name: model.accounts.activeProfile?.name,
                                            width: proxy.size.width, style: appearance.homeStyle, busy: startingPick, onTap: openPick, onAction: pickAction)
                            }
                            shelfList(HomeLayoutPrefs.shared.arranged(HiddenPicks.shared.visible(shelves)), width: proxy.size.width)
                            Button { editingHome = true } label: {
                                Label("Edit home", systemImage: "slider.horizontal.3")
                                    .font(.inter(15, .medium, relativeTo: .subheadline))
                                    .padding(.horizontal, 18).padding(.vertical, 10)
                                    .background(Capsule().fill(.white.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                            .accessibilityIdentifier("home.edit")
                        }
                    }
                }
                .padding(.bottom, 16)
            }
            // Chapters settles on each shelf's opening; every other layout scrolls freely.
            .scrollTargetBehavior(HomeScrollBehavior(snaps: appearance.homeStyle.snapsToShelves))
            .feedsChromeFold()
            .refreshable {
                if mood.selected != nil {
                    await mood.loadShelves(model.repository)
                    return
                }
                await mood.loadMoods(model.repository)
                await feed.refresh(model.repository, listener: model.accounts.listenerKey, signedIn: model.accounts.isSignedIn)
                await loadTopPicks(force: true)
            }
            .task {
                let stats = model.replayStats
                let covers = await Task.detached { stats.summary(for: .thisYear).songs.compactMap(\.song.thumbnailUrl).prefix(4).map { $0 } }.value
                rewrapCovers = Array(covers)
                let (repeating, rotation) = await Task.detached { () -> (Song?, Song?) in
                    // On repeat: the song played most this month, if it was played more than once.
                    let month = stats.summary(for: .thisMonth).songs
                    let top = month.first { $0.plays >= 2 && $0.song.thumbnailUrl != nil }?.song
                    // Back in rotation: a song played often this year that this month's plays have left behind.
                    let recent = Set(month.prefix(10).map(\.song.videoId))
                    let back = stats.summary(for: .thisYear).songs
                        .first { $0.plays >= 3 && $0.song.thumbnailUrl != nil && !recent.contains($0.song.videoId) && $0.song.videoId != top?.videoId }?.song
                    return (top, back)
                }.value
                onRepeatSong = repeating
                rotationSong = rotation
            }
            .task(id: model.accounts.listenerKey) { await loadDiscoveries() }
            .sheet(isPresented: $editingHome) {
                var seen = Set<String>()
                let titles = HiddenPicks.shared.visible(feed.state.value ?? []).map(\.title).filter { seen.insert($0).inserted }
                EditHomeSheet(titles: titles)
            }
            .background { HomeStyleBackdrop(style: appearance.homeStyle, heroArt: heroArt) }
            .overlay {
                if appearance.homeStyle.isTerminal, appearance.terminal.scanlines {
                    TerminalScanlines().ignoresSafeArea()
                }
            }
        }
        // Layouts follow the theme; only with Layout colours on do Cinematic and Mosaic Flow pin their own.
        .tint(appearance.homeStyle.followsTheme ? nil : appearance.homeStyle.accent)
        .modifier(HiddenBarTitle())
        .modifier(ReelBarClear(on: appearance.homeStyle.isReel && mood.selected == nil))
        .animation(Motion.expand, value: appearance.homeStyle)
        // VELORA's mark in the bar's leading slot; the palette (all appearance galleries) sits
        // with the account photo on the trailing side. Search is its own tab, so no second button.
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarLeading) { brand }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarLeading) { brand }
            }
        }
        .navigationTitle(L10n.listenNow)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            #if DEBUG
            if BrowseDebugLaunch.take("explore") != nil || BrowseDebugLaunch.target == "moodGenre" {
                model.router.select(.explore)
            } else if BrowseDebugLaunch.take("radio") != nil {
                // After the restored tab has settled.
                try? await Task.sleep(for: .seconds(8))
                model.router.select(.radio)
            } else if BrowseDebugLaunch.take("home") != nil {
                // Back to Home's own page, whatever the restored state left on top.
                try? await Task.sleep(for: .seconds(4))
                model.router.nowPlaying.close()
                model.router.select(.home)
                model.router.popToRoot()
            } else if let raw = BrowseDebugLaunch.take("pick:"), let index = Int(raw) {
                // Opens the Nth Top Picks card once they are in; "n" prints how many there are.
                try? await Task.sleep(for: .seconds(6))
                model.router.nowPlaying.close()
                model.router.select(.home)
                for _ in 0..<40 where topPicks.picks.count <= index { try? await Task.sleep(for: .seconds(1)) }
                let summary = topPicks.picks.enumerated().map { "\($0.offset): \($0.element.eyebrow) | \($0.element.title) | \($0.element.kind)" }.joined(separator: "\n")
                try? summary.write(toFile: "/private/tmp/claude-501/s/321236703283/scratchpad/picks.txt", atomically: true, encoding: .utf8)
                guard index < topPicks.picks.count else { return }
                let pick = topPicks.picks[index]
                let name = model.accounts.activeProfile?.name
                openPick(pick, title: pick.title.isEmpty ? TopPicks.stationTitle(name) : pick.title)
            } else if BrowseDebugLaunch.take("pickpage") != nil {
                try? await Task.sleep(for: .seconds(6))
                model.router.nowPlaying.close()
                if let seed = PickPageSeed(TopPick(id: "station", kind: .station, eyebrow: "Made for You"), title: "Shaik Sajid Hussain's Station") {
                    model.router.open(.pickPage(seed))
                }
            } else if let query = BrowseDebugLaunch.take("play:") {
                model.router.select(.search)
                model.router.pendingSearch = AppRouter.PendingSearch(query: query, play: true)
                // Then the full player, so a screenshot shows it.
                try? await Task.sleep(for: .seconds(15))
                model.router.nowPlaying.open()
            } else if let query = BrowseDebugLaunch.take("search:") {
                model.router.select(.search)
                model.router.pendingSearch = AppRouter.PendingSearch(query: query, play: false)
            } else if BrowseDebugLaunch.target?.hasPrefix("typing:") == true {
                model.router.select(.search)
            } else if BrowseDebugLaunch.take("recents") != nil {
                for song in BrowseDebugLaunch.sampleRecents { model.searchHistory.record(SearchHistoryEntity(song: song)) }
                model.searchHistory.record(SearchHistoryEntity(item: BrowseItem(
                    browseId: "UC_kRDKYrUlrbtrSiyu5Tflg", title: "Daft Punk", subtitle: "", thumbnailUrl: nil, type: .artist)))
                model.router.select(.search)
            }
            #endif
        }
        #if DEBUG
        // `-redesignOpen album | playlist`: once the feed is in, opens the first real album or playlist
        // card it carries (for the theme audit's detail pages).
        .task(id: feed.state.value?.count ?? 0) {
            guard let target = RedesignDebugLaunch.target, target == "album" || target == "playlist",
                  !RedesignDebugLaunch.openedDetail, let shelves = feed.state.value else { return }
            let prefix = target == "album" ? "MPRE" : "VL"
            guard let item = shelves.flatMap(\.items).first(where: { $0.browseId?.hasPrefix(prefix) == true }) else { return }
            RedesignDebugLaunch.openedDetail = true
            openItem(item, shelfTitle: "")
        }
        #endif
        .task { await mood.loadMoods(model.repository) }
        // The Library widget shows the daily mixes Home loaded.
        .task(id: feed.state.value?.count ?? 0) {
            guard let shelves = feed.state.value else { return }
            WidgetPublisher.shared.noteMixes(shelves.first(where: HomeLeadOrder.isDailyMixes)?.items ?? [], model: model)
        }
        // After the feed, which carries the account's mixes.
        .task(id: "\(model.accounts.listenerKey ?? "")|\(feed.state.value != nil)") { await loadTopPicks() }
        .task(id: model.accounts.listenerKey) {
            // A different listener (sign-in, profile switch, sign-out) gets their own feed.
            guard !feed.isLoaded(for: model.accounts.listenerKey) else { return }
            reload()
        }
        // A container: without this the screen identifier lands on every child and hides theirs.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.home")
        .alert("Couldn't start that pick", isPresented: $pickFailed) {
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func reloadPictures() {
        Haptics.shared.play(.resume)
        ArtworkReload.shared.reload()
        model.player.notice = QueueNotice(message: "Reloading pictures", symbol: "arrow.clockwise")
    }

    /// The wordmark, with the year's Replay beside it through December (as on Android).
    private var brand: some View {
        HStack(spacing: 5) {
            // Tighter beside the pill, or the bar folds the palette and photo into a "…" menu.
            HomeBrandMark(compact: ReplayYearPill.year(on: .now) != nil)
                .contentShape(Rectangle())
                // Three taps on the logo: load any missing pictures again.
                .onTapGesture(count: 3) { reloadPictures() }
                .accessibilityAction(named: "Reload pictures") { reloadPictures() }
            if let year = ReplayYearPill.year(on: .now) {
                ReplayYearPill(year: year) { model.router.open(.replay) }
            }
        }
        .fixedSize()
    }

    @ViewBuilder
    private func shelfList(_ shelves: [HomeShelf], width: CGFloat) -> some View {
        if appearance.homeStudio.enabled {
            studioFeed(shelves, width: width)
        } else if appearance.homeStyle.drawsWholeFeed {
            // Spotlight: the shelves as tabs, one on the stage at a time.
            SpotlightHome(shelves: HomeLeadOrder.ordered(shelves), width: width,
                          onOpen: { item, shelf in openItem(item, shelfTitle: shelf.title) },
                          onMenu: openMenu,
                          onNearEnd: {
                              guard !feed.loadingMore, feed.continuation != nil else { return }
                              let catalog = model.repository
                              Task { await feed.loadMore(catalog) }
                          })
                .padding(.top, 4)
        } else {
            // Daily Feed opens the way YouTube Music's Home does (Quick picks, Listen again, Mixed for you); Albums & singles and the rest follow.
            let lead = appearance.homeStyle.isDailyFeed && mood.selected == nil ? HomeLeadOrder.dailyFeedLead(shelves) : shelves
            let ordered = HomeLeadOrder.withSpeedDial(HomeLeadOrder.ordered(lead), speedDial: mood.selected == nil ? speedDialShelf : nil)
            // Reel: the posters, then Recents, then the rest (the hero draws Recents itself).
            feedList(appearance.homeStyle.isReel && mood.selected == nil ? ordered.filter { !Self.isRecents($0) } : ordered, width: width)
        }
    }

    /// The picked mood's shelves, drawn in the current layout. They come in one page.
    @ViewBuilder
    private func moodFeed(width: CGFloat) -> some View {
        switch mood.state {
        case .loading:
            FeedSkeleton(width: width)
        case .error(let message):
            BrowseMessage(message: message, actionTitle: L10n.retry) {
                Task { await mood.loadShelves(model.repository) }
            }
        case .success(let all):
            let shelves = HiddenPicks.shared.visible(all)
            if appearance.homeStyle.drawsWholeFeed {
                SpotlightHome(shelves: shelves, width: width,
                              onOpen: { item, shelf in openItem(item, shelfTitle: shelf.title) },
                              onMenu: openMenu, onNearEnd: {})
                    .padding(.top, 4)
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(shelves.enumerated()), id: \.element.feedKey) { index, shelf in
                        shelfView(index: index, shelf: shelf, width: width)
                            .homeReveal("mood.\(shelf.feedKey)", on: index > 0)
                            .prefetchingShelfCovers(after: index, in: shelves)
                    }
                }
            }
        }
    }

    /// Home Studio: the listener's sections in their order and styles, then the rest of the feed.
    private func studioFeed(_ shelves: [HomeShelf], width: CGFloat) -> some View {
        let arranged = HomeStudioArrangement.arrange(appearance.homeStudio, liked: feed.liked, shelves: shelves)
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(arranged.placed.prefix(arranged.moreAt))) { placed in
                placedSection(placed, width: width)
            }
            if let more = arranged.more {
                // The rest of the feed, each shelf in More Music's style, where it sits in the studio.
                ForEach(arranged.rest, id: \.feedKey) { shelf in
                    HomeStudioSection(entry: more, shelf: shelf, width: width,
                                      onOpen: { item in openItem(item, shelfTitle: shelf.title) }, onMenu: openMenu)
                        .onAppear {
                            onScreen.insert(shelf.feedKey)
                            loadMoreIfNearEnd()
                        }
                        .onDisappear { onScreen.remove(shelf.feedKey) }
                }
            }
            ForEach(Array(arranged.placed.dropFirst(arranged.moreAt))) { placed in
                placedSection(placed, width: width)
            }
            if feed.loadingMore {
                ShelfCardsSkeleton()
            }
        }
    }

    private func placedSection(_ placed: HomeStudioArrangement.Placed, width: CGFloat) -> some View {
        HomeStudioSection(entry: placed.entry, shelf: placed.shelf, width: width,
                          onOpen: { item in openItem(item, shelfTitle: placed.shelf.title) }, onMenu: openMenu)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("home.studio.\(placed.entry.section.rawValue)")
    }


    /// The shelves in the order they are drawn, each with its place in the feed. Compact Daily
    /// draws Recents above its opening shortcuts; the opening keeps its place in the feed.
    private func displayOrder(_ shelves: [HomeShelf]) -> [(position: Int, index: Int, shelf: HomeShelf)] {
        var entries = shelves.enumerated().map { (position: $0.offset, index: $0.offset, shelf: $0.element) }
        if appearance.homeStyle == .compactDaily, mood.selected == nil, entries.count > 1, Self.isRecents(entries[1].shelf) {
            entries.swapAt(0, 1)
            entries[0].position = 0
            entries[1].position = 1
        }
        return entries
    }

    private func feedList(_ shelves: [HomeShelf], width: CGFloat) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            // Keyed by position and title, like HomeScreen.kt's `shelf.title + index`.
            ForEach(displayOrder(shelves), id: \.shelf.feedKey) { entry in
                let index = entry.index, shelf = entry.shelf
                shelfView(index: index, shelf: shelf, width: width)
                    .homeReveal("shelf.\(shelf.feedKey)", on: !(index == 0 && mood.selected == nil), covers: !shelf.isMostlySongs)
                    .onAppear {
                        onScreen.insert(shelf.feedKey)
                        // Re-checked for every shelf that comes into view rather than on the edge
                        // of "the tail is visible": a page that appends a shelf or two leaves the
                        // list still near its end, and must ask again (HomeScreen.kt).
                        loadMoreIfNearEnd()
                    }
                    .onDisappear { onScreen.remove(shelf.feedKey) }
                    .prefetchingShelfCovers(after: index, in: shelves)
                // Metrolist's "Moods & genres" block follows Live performances.
                if shelf.feedKey == "live performances", mood.selected == nil, !mood.allMoods.isEmpty {
                    HomeMoodsGenres(moods: mood.allMoods) { model.router.open(.moodGenre($0)) }
                }
                // The listener's artists: new releases, live shows, similar-artist panels, after the first shelves.
                if entry.position == 1, mood.selected == nil, !topPicks.artistPages.isEmpty {
                    HomeArtistSections(shelves: ArtistShelves.make(from: topPicks.artistPages), width: width,
                                       onOpen: { item in openItem(item, shelfTitle: "For you") })
                        .padding(.top, 8)
                }
                // Compact Daily: Recents, then Top Picks, then the shortcuts (Albums & singles). Daily Feed: Listen again, then Top Picks.
                if entry.position == 0, mood.selected == nil, model.accounts.isSignedIn, !allPicks.isEmpty,
                   appearance.homeStyle == .compactDaily || appearance.homeStyle.isDailyFeed || Self.opensWithOwnHero(appearance.homeStyle) {
                    TopPicksRow(picks: allPicks, name: model.accounts.activeProfile?.name,
                                width: width, style: appearance.homeStyle, busy: startingPick, onTap: openPick, onAction: pickAction)
                }
            }
            if feed.loadingMore {
                ShelfCardsSkeleton()
            }
        }
        .scrollTargetLayout(isEnabled: appearance.homeStyle.snapsToShelves)
        // Changing the layout re-orders the shelves (Compact Daily leads with Recents). Animated,
        // that showed the old order first, with Albums & singles on top, and slid into the new one.
        .transaction(value: appearance.homeStyle) { $0.animation = nil }
        .onChange(of: feed.loadingMore) { _, busy in
            // A page that settled with the tail still on screen asks for the next one straight
            // away (HomeScreen.kt restarts its check on `loadingMore`). Only with the tail in view:
            // asking whenever a page settled would walk the whole feed with the reader at the top.
            if !busy { loadMoreIfNearEnd() }
        }
    }

    @ViewBuilder
    private func shelfView(index: Int, shelf: HomeShelf, width: CGFloat) -> some View {
        let open: (ShelfItem) -> Void = { item in openItem(item, shelfTitle: shelf.title) }
        if let line = appearance.homeStyle.line, index > 0,
           (line == .dot && Self.isRecents(shelf)) || (mood.selected == nil && HomeLeadOrder.isDailyMixes(shelf)) {
            // Drawn by the opening: Recently Played, and the mixes in its hero.
            EmptyView()
        } else if Self.isRecents(shelf) {
            if appearance.homeStyle.isTerminal || appearance.homeStyle.line != nil {
                // The terminal layouts are lists already.
                StyledShelfRow(style: appearance.homeStyle, shelf: shelf, index: index, width: width, onOpen: open, onMenu: openMenu)
            } else if settings.homeRecentsViewType == .list {
                // Columns of tracks (or Native Elegance's own cards): the original Recents.
                RecentShelf(shelf: shelf, width: width, onOpen: open, onMenu: openMenu)
            } else {
                // As cards, Recents takes the layout's cards like every other shelf, keeping
                // its button to switch to the track columns.
                StyledShelfRow(style: appearance.homeStyle, shelf: shelf, index: index, width: width, onOpen: open, onMenu: openMenu)
                    .overlay(alignment: .topTrailing) {
                        RecentsLayoutToggle()
                            .padding(.trailing, BrowseMetrics.gutter - 4)
                            .padding(.top, 10)
                    }
            }
        } else if shelf.isVideoShelf {
            // Videos keep their wide frame in every layout, under the layout's heading.
            VStack(alignment: .leading, spacing: 0) {
                StyledShelfHeader(style: appearance.homeStyle, shelf: shelf, index: index)
                VideoCardsRow(items: shelf.items, onOpen: open, onMenu: openMenu)
            }
            .padding(.bottom, BrowseMetrics.shelfBottom)
        } else if index == 0 {
            // The layout's hero leads every layout; Recents follows it (HomeLeadOrder).
            StyledHomeHero(style: appearance.homeStyle, shelf: shelf, width: width, onOpen: open, onMenu: openMenu)
                .environment(\.homeLikedShelf, feed.liked)
                .environment(\.homeReelHero, appearance.homeStyle.isReel && mood.selected == nil ? reelHero : nil)
                .environment(\.homeReelPicks, reelShowsPicksRow && model.accounts.isSignedIn && !allPicks.isEmpty && mood.selected == nil
                    ? AnyView(TopPicksRow(picks: allPicks, name: model.accounts.activeProfile?.name,
                                          width: width, style: appearance.homeStyle, busy: startingPick, onTap: openPick, onAction: pickAction))
                    : nil)
                .environment(\.homeReelChips, appearance.homeStyle.isReel && mood.selected == nil && !mood.moods.isEmpty
                    ? AnyView(HomeMoodChips(moods: mood.moods, selected: mood.selected) { mood.toggle($0, catalog: model.repository) })
                    : nil)
                .environment(\.homePulsePicks, appearance.homeStyle == .monthlyPulse && model.accounts.isSignedIn && !allPicks.isEmpty && mood.selected == nil
                    ? AnyView(TopPicksRow(picks: allPicks, name: model.accounts.activeProfile?.name,
                                          width: width, style: .prism, busy: startingPick, onTap: openPick, onAction: pickAction))
                    : nil)
                .environment(\.homeReelRecents, appearance.homeStyle.isReel && mood.selected == nil
                    ? HomeLeadOrder.ordered(feed.state.value ?? []).first(where: Self.isRecents) : nil)
                .environment(\.homeRecentShelf, mood.selected == nil ? feed.state.value?.first(where: Self.isRecents) : nil)
                .environment(\.homeMixShelf, mood.selected == nil ? feed.state.value?.dropFirst().first(where: HomeLeadOrder.isDailyMixes) : nil)
        } else {
            StyledShelfRow(style: appearance.homeStyle, shelf: shelf, index: index, width: width, onOpen: open, onMenu: openMenu)
        }
    }

    /// Reel keeps its turning hero; a Top Picks look chosen from the hero's button (anything but Reel itself) adds that row under it.
    private var reelShowsPicksRow: Bool {
        appearance.homeStyle.isReel && [.squares, .tall, .circles, .wide].contains(picksLook)
    }

    /// Speed dial: the songs the listener plays most, as the opening shelf of every layout (Metrolist's first shelf).
    private var speedDialShelf: HomeShelf? {
        // The same song uploaded twice (a video and the track) shows once.
        var seen = Set<String>()
        let songs = model.replayStats.summary(for: .allTime).songs.map(\.song)
            // "Don't recommend this" and thumbs-down take a song off Speed dial too.
            .filter { !HiddenPicks.shared.ids.contains($0.videoId) && model.likeState.status(for: $0.videoId) != .dislike }
            .filter { seen.insert($0.title.lowercased() + "|" + $0.artist.lowercased()).inserted }
            .prefix(36)
        guard songs.count >= 4 else { return nil }
        let items = songs.map { ShelfItem(title: $0.title, subtitle: $0.artist, thumbnailUrl: $0.thumbnailUrl, videoId: $0.videoId, browseId: nil) }
        return HomeShelf(title: "Speed dial", items: items)
    }

    /// The layouts whose own opening replaces the plain Top Picks row above the feed: it follows that opening instead.
    private static func opensWithOwnHero(_ style: HomeStyle) -> Bool {
        (style.isConcept && style != .monthlyPulse) || style.isShowcase || style.isTerminal || style.line != nil
    }

    /// Reel's hero: the song that's playing (when one is), then each Top Pick.
    private var reelHero: AnyView? {
        var entries: [ReelEntry] = []
        if let song = player?.currentSong {
            let playing = player?.playWhenReady ?? false
            entries.append(ReelEntry(id: "now", eyebrow: "Continue", title: song.title, subtitle: song.artist,
                                     image: song.thumbnailUrl, action: playing ? "Pause" : "Play",
                                     onTap: { player?.togglePlayPause() }))
        }
        if !rewrapCovers.isEmpty {
            let year = String(Calendar.current.component(.year, from: Date()))
            entries.append(ReelEntry(id: "rewrap", eyebrow: "Replay", title: "Your yearly\nrewrap is here", subtitle: "", image: nil,
                                     action: "View", onTap: { model.router.open(.replay) }, rewrapYear: year, covers: rewrapCovers))
        }
        if model.accounts.isSignedIn {
            let picks = ReelEntry.pickEntries(heroPicks, name: model.accounts.activeProfile?.name,
                                              onTap: { pick, title in openPick(pick, title: title) }, onAction: pickAction)
            let shown = Set(entries.map(\.title))
            let found = ReelEntry.discoverEntries(discoveries.filter { !shown.contains($0.song.title) }) { song in
                player?.tapPlaySong(song, source: QueueSource(title: "Made for You", type: .home))
            }
            entries += ReelEntry.inTurns(found, picks)
        }
        // Own-listening cards sit among the picks rather than piled behind them: one early, one later.
        var own: [ReelEntry] = []
        for (song, eyebrow) in [(onRepeatSong, "On repeat"), (rotationSong, "Back in rotation")] {
            guard let song, !entries.contains(where: { $0.id == "now" && $0.title == song.title }) else { continue }
            let source = QueueSource(title: eyebrow, type: .home)
            own.append(ReelEntry(id: "own-\(song.videoId)", eyebrow: eyebrow, title: song.title, subtitle: song.artist, image: song.thumbnailUrl,
                                 action: "Play", onTap: { player?.tapPlaySong(song, source: source) }))
        }
        for (index, card) in own.enumerated() {
            entries.insert(card, at: min(entries.count, 2 + index * 2))
        }
        guard !entries.isEmpty else { return nil }
        let turn = heroTurn % entries.count
        entries = Array(entries[turn...] + entries[..<turn])
        return AnyView(ReelHero(entries: entries, width: UIScreen.main.bounds.width))
    }

    private static func isRecents(_ shelf: HomeShelf) -> Bool {
        shelf.title.caseInsensitiveCompare(recentsTitle) == .orderedSame
    }

    /// The artwork that lights the artwork-lit layouts: the hero's first card.
    private var heroArt: String? {
        guard let shelves = feed.state.value else { return nil }
        return HomeLeadOrder.ordered(shelves).first?.items.first?.thumbnailUrl
    }

    /// The Recents shelf's title as the repository names it (HomeScreen.kt's `RECENTS_TITLE`).
    static let recentsTitle = "Recents"

    private func reload() {
        let catalog = model.repository
        let listener = model.accounts.listenerKey
        let signedIn = model.accounts.isSignedIn
        onScreen.removeAll()
        // Unstructured, like Android's viewModelScope: leaving the tab mid-load must not cancel
        // the requests and strand the page on its skeleton.
        Task { await feed.load(catalog, listener: listener, signedIn: signedIn) }
    }

    /// HomeScreen.kt's paging check: nothing in flight (a continuation page or a first-page
    /// request), a page left to ask for, and one of the last three shelves on screen.
    private func loadMoreIfNearEnd() {
        guard !feed.loadingMore, feed.continuation != nil, let shelves = feed.state.value else { return }
        guard shelves.suffix(3).contains(where: { onScreen.contains($0.feedKey) }) else { return }
        let catalog = model.repository
        Task { await feed.loadMore(catalog) }
    }

    /// MainActivity's Home `onItemClick`: a song card starts a one-off from itself; any other card
    /// opens its page.
    private func openItem(_ item: ShelfItem, shelfTitle: String) {
        BrowseNavigator(app: model).openCard(item, source: QueueSource(title: shelfTitle, type: .home))
    }

    /// The Top Picks row on every layout but Reel: the same cards, with the listener's own songs among them — the one on repeat,
    /// a favourite back in rotation, and what they may like from the songs they play — as Reel's hero has them.
    /// Reel's hero cards: the picks with "Random plays" third.
    private var heroPicks: [TopPick] {
        var out = topPicks.picks
        guard !out.isEmpty else { return out }
        out.insert(randomPick(from: out), at: min(out.count, 2))
        return out
    }

    /// The "Random plays" card, its covers taken from the other picks and the liked songs.
    private func randomPick(from picks: [TopPick]) -> TopPick {
        var rollCovers: [String] = []
        for url in picks.flatMap(\.covers) + picks.compactMap(\.image) + (feed.liked?.items.compactMap(\.thumbnailUrl) ?? []) where !rollCovers.contains(url) { rollCovers.append(url) }
        return TopPick(id: "random", kind: .randomPlay, eyebrow: "Gacha here!", title: "Random plays", covers: Array(rollCovers.prefix(14)))
    }

    private var allPicks: [TopPick] {
        var own: [TopPick] = []
        for (song, eyebrow) in [(onRepeatSong, "On repeat"), (rotationSong, "Back in rotation")] {
            guard let song else { continue }
            own.append(TopPick(id: "own-\(song.videoId)", kind: .artistAndSimilar(seed: song.videoId), eyebrow: eyebrow, title: song.title, image: song.thumbnailUrl))
        }
        for entry in ReelEntry.discoverEntries(discoveries, onTap: { _ in }) {
            let words = (entry.lead + " " + (entry.because ?? "")).trimmingCharacters(in: .whitespaces)
            own.append(TopPick(id: entry.id, kind: .artistAndSimilar(seed: String(entry.id.dropFirst(5))), eyebrow: words, title: entry.title, image: entry.image))
        }
        var out = topPicks.picks
        guard !out.isEmpty else { return out }
        let shown = Set(out.map(\.title))
        for (index, pick) in own.filter({ !shown.contains($0.title) }).enumerated() {
            out.insert(pick, at: min(out.count, 2 + index * 2))
        }
        // "Random plays" sits third: a tap rolls a dice and plays a random song of the listener's.
        out.insert(randomPick(from: out), at: min(out.count, 2))
        // The yearly rewrap closes the row.
        if !rewrapCovers.isEmpty {
            out.append(TopPick(id: "rewrap", kind: .replay, eyebrow: "Replay", title: "Your yearly rewrap", covers: rewrapCovers))
        }
        return out
    }

    /// Songs to put forward from the ones the listener plays: for three of this year's favourites picked at random,
    /// the first song YouTube Music plays on after it that they have not heard.
    private func loadDiscoveries() async {
        let stats = model.replayStats
        let ranked = await Task.detached { stats.summary(for: .thisYear).songs.prefix(12).map { $0.song } }.value
        let heard = Set(ranked.map(\.videoId))
        let likedIds = Set((feed.liked?.items ?? []).compactMap(\.videoId))
        var out: [ReelEntry.Discover] = []
        for seed in ranked.shuffled().prefix(3) {
            guard let next = try? await model.repository.radio(videoId: seed.videoId),
                  let song = next.first(where: { candidate in
                      candidate.videoId != seed.videoId && !heard.contains(candidate.videoId) && candidate.thumbnailUrl != nil
                          && !out.contains(where: { $0.song.videoId == candidate.videoId })
                  }) else { continue }
            out.append(.init(song: song, seed: seed, seedLiked: likedIds.contains(seed.videoId)))
        }
        discoveries = out
    }

    private func loadTopPicks(force: Bool = false) async {
        guard model.accounts.isSignedIn, let shelves = feed.state.value else { return }
        let (picks, repository, listener) = (topPicks, model.repository, model.accounts.listenerKey)
        // Unstructured, like `reload`: leaving the tab mid-load must not cancel the requests.
        await Task { await picks.load(repository, listener: listener, shelves: shelves, force: force) }.value
    }

    /// A card opens its page (a release its album or single); only what has no page plays.
    /// Long press on a Top Pick: fetch its songs, then play, shuffle or queue them.
    private func pickAction(_ pick: TopPick, title: String, action: PickMenuAction) {
        guard action != .hide, let player else { return }
        let repository = model.repository
        Task {
            let songs = await TopPicks.queue(pick, from: repository)
            if songs.isEmpty {
                pickFailed = true
                return
            }
            let source = QueueSource(title: title, type: .home)
            switch action {
            case .play: player.play(songs, startAt: 0, source: source)
            case .shuffle: _ = player.shufflePlay(songs, source: source)
            case .playNext: _ = player.playNext(songs)
            case .addToQueue: _ = player.addToQueue(songs)
            case .hide: break
            }
        }
    }

    private func openPick(_ pick: TopPick, title: String) {
        if case .replay = pick.kind {
            model.router.open(.replay)
            return
        }
        if case .latestRelease(let browseId) = pick.kind {
            openItem(ShelfItem(title: title, subtitle: "", thumbnailUrl: pick.image, videoId: nil, browseId: browseId),
                     shelfTitle: "Top Picks for You")
            return
        }
        if case .randomPlay = pick.kind {
            rollTheDice(pick)
            return
        }
        // In every layout a card opens its list (Prism and Reel's behaviour): stations and moods a page of
        // their tracks, a mix its own page.
        if let seed = PickPageSeed(pick, title: title) {
            model.router.open(.pickPage(seed))
            return
        }
        switch pick.kind {
        case .mix(let browseId, _), .discovery(let browseId?, _, _):
            openItem(ShelfItem(title: title, subtitle: "", thumbnailUrl: pick.image, videoId: nil, browseId: browseId),
                     shelfTitle: "Top Picks for You")
            return
        default: break
        }
        guard startingPick == nil, let player else { return }
        startingPick = pick.id
        let repository = model.repository
        Task {
            let songs = await TopPicks.queue(pick, from: repository)
            startingPick = nil
            if songs.isEmpty {
                pickFailed = true
            } else {
                player.play(songs, startAt: 0, source: QueueSource(title: title, type: .home))
            }
        }
    }

    /// The roll: covers flicker on the card for at least 2.4 seconds while a random song is picked from the listener's own
    /// music, slow down and land on it (about 2.2 s), and then it plays.
    private func rollTheDice(_ pick: TopPick) {
        guard startingPick == nil, let player else { return }
        startingPick = pick.id
        let roll = RandomRoll.shared
        roll.winner = nil
        roll.phase = .rolling
        let repository = model.repository
        Task {
            async let songs = TopPicks.queue(pick, from: repository)
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            let queue = await songs
            guard let first = queue.first else {
                roll.phase = .idle
                startingPick = nil
                pickFailed = true
                return
            }
            roll.winner = first
            roll.phase = .landed
            // The landing slows down over about 1.2 s and the winner holds for a beat before it plays.
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            player.play(queue, startAt: 0, source: QueueSource(title: "Random plays", type: .home))
            roll.phase = .idle
            startingPick = nil
        }
    }

    /// MainActivity's `onShelfLongPress`.
    private func openMenu(_ item: ShelfItem) {
        BrowseNavigator(app: model).openCardMenu(item)
    }
}

extension HomeShelf {
    /// A shelf's identity in a feed: titles are unique there (the feed de-duplicates by title).
    var feedKey: String { title.lowercased() }
}

/// Common.kt's `SignInBanner`: a rounded panel inviting the guest to sign in.
struct SignInBanner: View {
    let onSignIn: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Side by side as on Android; at the accessibility text sizes the button drops under the
        // text, or the pair runs off the screen's edge.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.signInYoutubeMusic)
                    .font(BrowseFont.title)
                    .foregroundStyle(.primary)
                Text(L10n.personalizedRecommendations)
                    .font(BrowseFont.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(L10n.signIn, action: onSignIn)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onSignIn)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSignIn() }
        .accessibilityIdentifier("home.signInBanner")
    }
}

/// Common.kt's `MessageState`: a centred line of text and, optionally, one action under it.
struct BrowseMessage: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            Text(message)
                .font(.inter(17, .regular, relativeTo: .body))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, BrowseMetrics.gutter + 12)
        .padding(.vertical, 48)
        .accessibilityIdentifier("browse.message")
    }
}

/// The original VELORA header mark: the logo and the letter-spaced wordmark.
private struct HomeBrandMark: View {
    var compact = false
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        HStack(spacing: compact ? 5 : 8) {
            if let terminal = TerminalKit.home {
                // A prompt in place of the picture and the spaced wordmark.
                Text(">_ " + Brand.name.uppercased())
                    .font(.system(size: compact ? 13 : 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(terminal.accent)
            } else if AppearanceStore.shared.homeStyle.line == .dot {
                DotText(text: Brand.name.uppercased(), height: compact ? 15 : 20)
                    .frame(width: (compact ? 15 : 20) * CGFloat(Brand.name.count * 6 - 1) / 7, height: compact ? 15 : 20)
                DotLevels(color: theme.accentColor)
            } else {
                // The logo alone (the name is in the accessibility label).
                VeloraLogo(size: compact ? 20 : 26)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Brand.name)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("home.brand")
    }
}

/// Home keeps its title for the back button on pushed pages, but does not draw it.
struct HiddenBarTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.toolbar(removing: .title)
        } else {
            content.toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } }
        }
    }
}
