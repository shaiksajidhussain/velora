import BitChordCore
import SwiftUI

// Ports the scaffold of MainActivity.kt: four tabs (FloatingBottomBar), each with its own page
// stack, the mini player riding above the tab bar, the queue-action toast, sheets over everything,
// and Now Playing rising from the mini player.

/// The app's tab shell.
struct RootTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(LikeState.self) private var likeState
    @Environment(SearchHistory.self) private var searchHistory
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var downloadsReady = false

    var body: some View {
        @Bindable var router = router
        tabs
        .sheet(item: $router.sheet) { sheet in
            presented(SheetDestination(sheet: sheet))
        }
        .fullScreenCover(isPresented: router.nowPlaying.presentation) {
            // Not themed: the player is always dark, and a forced Light theme from here would
            // compete with its own `.preferredColorScheme(.dark)`.
            presented(NowPlayingScreen(), themed: false)
                // The tabs stay drawn under the player, so pulling it down shows them.
                .presentationBackground(.clear)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom }) {
            router.nowPlaying.travel = $0
        }
        .onChange(of: player.currentSong == nil) { _, nothingLoaded in
            // The queue was cleared under an open player.
            if nothingLoaded { router.nowPlaying.close() }
        }
        .environment(\.downloadsReady, downloadsReady)
        // The account menu's answer for the identity requests act as (MainViewModel's
        // `loadAccount` after every identity change): the top bar's photo and the account card.
        .task(id: model.accounts.listenerKey) {
            guard model.accounts.isSignedIn, model.accounts.account == nil else { return }
            await model.accounts.refreshAccount()
        }
        .task {
            // AppModel opens the download manager a moment after launch, off the first frame; the
            // top bar's batch indicator reads it only after that.
            try? await Task.sleep(for: .seconds(2.5))
            downloadsReady = true
        }
        #if DEBUG
        .task { openAccountDebugTarget() }
        .task {
            // `-redesignOpenPlayer YES`: opens Now Playing over the restored queue, for
            // screenshots of the player layouts. Plays nothing.
            guard UserDefaults.standard.bool(forKey: "redesignOpenPlayer") else { return }
            for _ in 0..<40 where player.currentSong == nil { try? await Task.sleep(for: .milliseconds(250)) }
            if player.currentSong != nil { router.nowPlaying.open() }
        }
        .task {
            // `-redesignOpen …` (RedesignDebugLaunch): screens for the redesign's screenshots.
            switch RedesignDebugLaunch.target {
            case "settings", "appearance", "themes", "homeGallery", "playerGallery", "libraryGallery", "presets", "backgrounds", "packs", "studio", "fonts", "lyrics", "lockScreen":
                router.open(.settings)
            case "profile": router.open(.profile, in: .library)
            case "appearanceSheet": router.present(.appearance)
            case "explore": router.select(.explore)
            case "search": router.select(.search)
            case "artist":
                router.open(.artist(browseId: "UC_kRDKYrUlrbtrSiyu5Tflg", seed: BrowseItem(
                    browseId: "UC_kRDKYrUlrbtrSiyu5Tflg", title: "Daft Punk", subtitle: "", thumbnailUrl: nil, type: .artist)))
            default: break
            }
        }
        .dockProbe()
        .overlay(alignment: .topTrailing) { NoticeProbe() }
        #endif
    }

    /// A sheet or cover hung from the TabView, given the environment this view reads. On a Mac
    /// (Catalyst) such a presentation does not inherit it, and its first view reading `AppModel`
    /// stops the app. Passed on from what is here rather than rebuilt from `AppModel`, so a host
    /// that wires its own player or settings keeps them.
    private func presented<Content: View>(_ content: Content, themed: Bool = true) -> some View {
        content
            .modifier(SheetCanvas(themed: themed))
            .environment(model)
            .environment(router)
            .environment(player)
            .environment(settings)
            .environment(likeState)
            .environment(searchHistory)
            .environment(\.locale, locale)
            .environment(\.layoutDirection, layoutDirection)
            // Light and Dark force the theme on presented screens too (Theme.kt); so does a
            // pinned appearance theme. Now Playing is unthemed: it draws over its artwork.
            .appearanceRoot(AppearanceStore.shared, fallback: settings.themeMode.colorScheme, pinned: themed)
    }

    #if DEBUG
    /// `-accountOpen …` (AccountDebugLaunch): the account pages open on the Home tab, stacked the
    /// way they are reached (Settings → Account & integrations → Discord).
    private func openAccountDebugTarget() {
        switch AccountDebugLaunch.target {
        case .account, .listenBrainzToken, .lastfmLogin:
            router.open(.settings)
            router.open(.account)
        case .discord, .discordToken, .discordStatus, .discordLogin:
            router.open(.settings)
            router.open(.account)
            router.open(.discord)
        case .profiles: router.present(.profileSwitcher)
        case .signIn: router.present(.googleSignIn)
        case .library: router.selectedTab = .library
        case nil: break
        }
    }
    #endif

    /// The tabs. On iOS 26 they are native Liquid Glass tabs: Search takes the search role (its
    /// own floating button) and the bar shrinks while a page scrolls down.
    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 26.0, *) {
            TabView(selection: tabSelection) {
                ForEach(AppTab.allCases) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab, role: tab == .search ? .search : nil) {
                        TabStack(tab: tab)
                    }
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            TabView(selection: tabSelection) {
                ForEach(AppTab.allCases) { tab in
                    TabStack(tab: tab)
                        .tabItem { Label(tab.title, systemImage: tab.symbol) }
                        .tag(tab)
                }
            }
        }
    }

    /// Goes through the router so re-selecting a tab pops it to its root and the Search tab
    /// focuses its field.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { router.selectedTab },
            set: { tab in
                if tab != router.selectedTab { Haptics.shared.play(.select) }
                router.select(tab)
            }
        )
    }
}

/// One tab: its root screen in a NavigationStack over the router's path for it, with the mini
/// player and the queue notice inset above the tab bar so every page scrolls clear of them.
struct TabStack: View {
    let tab: AppTab
    @Environment(AppRouter.self) private var router
    @Environment(\.colorScheme) private var windowScheme

    var body: some View {
        NavigationStack(path: pathBinding) {
            root
                .themedCanvas()
                .appTopBar(TopBarPlacement(tab: tab, route: nil, path: router.path(for: tab)))
                .navigationDestination(for: AppRoute.self) { route in
                    RouteDestination(route: route)
                        .themedCanvas()
                        .appTopBar(TopBarPlacement(tab: tab, route: route, path: router.path(for: tab)))
                        .modifier(LayoutScheme(scheme: layoutScheme == nil ? nil : windowScheme))
                }
        }
        // Only with Layout colours on: the Home or Library layout's designed scheme, navigation bar
        // included; pages pushed from it keep the window's. Off (the default) pins nothing.
        .modifier(LayoutScheme(scheme: layoutScheme))
        // The global background, behind the stack (the tab view's own container is opaque and cannot
        // be cleared on iOS). Still, so every tab's copy is the same picture.
        .background {
            if AppearanceStore.shared.background.isGlobal { GlobalBackdrop(background: AppearanceStore.shared.background) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomAccessory(tab: tab)
        }
    }

    /// The scheme the tab's layout pins, with Layout colours on.
    private var layoutScheme: ColorScheme? {
        switch tab {
        case .home: AppearanceStore.shared.homeStyle.scheme
        case .library: AppearanceStore.shared.libraryAppearance.scheme
        case .explore, .search: nil
        }
    }

    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: tab) }, set: { router.setPath($0, for: tab) })
    }

    @ViewBuilder
    private var root: some View {
        switch tab {
        case .home: HomeScreen()
        case .explore: ExploreScreen()
        case .library: LibraryScreen()
        case .search: SearchScreen()
        }
    }
}

/// The queue notice and the mini player, stacked above the tab bar.
private struct BottomAccessory: View {
    let tab: AppTab
    @Environment(PlayerController.self) private var player

    var body: some View {
        VStack(spacing: 8) {
            if let notice = player.notice {
                QueueNoticeView(notice: notice)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice.id) {
                        try? await Task.sleep(for: .seconds(2.5))
                        guard player.notice?.id == notice.id else { return }
                        withAnimation(.easeOut(duration: 0.25)) { player.notice = nil }
                    }
            }
            if player.currentSong != nil {
                MiniPlayer(tab: tab)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, player.currentSong == nil && player.notice == nil ? 0 : 8)
        .animation(.spring(duration: 0.3), value: player.notice?.id)
        .animation(.spring(duration: 0.3), value: player.currentSong == nil)
    }
}

/// The screen for a pushed route.
struct RouteDestination: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .album(let browseId, let seed), .playlist(let browseId, let seed):
            AlbumPlaylistScreen(browseId: browseId, seed: seed)
        case .artist(let browseId, let seed):
            ArtistScreen(browseId: browseId, seed: seed)
        case .moodGenre(let moodGenre):
            MoodGenreScreen(moodGenre: moodGenre)
        case .history:
            HistoryScreen()
        case .offlineBackup:
            OfflineBackupScreen()
        case .folder(let folder):
            DownloadsScreen(folder: folder)
        case .networkLibrary(let kind):
            NetworkLibraryScreen(kind: kind)
        case .settings:
            SettingsScreen()
        case .equalizer:
            EqualizerScreen()
        case .sources:
            SourcesScreen()
        case .account:
            AccountScreen()
        case .discord:
            DiscordScreen()
        case .listenTogether:
            ListenTogetherScreen()
        case .profile:
            ProfileScreen()
        case .smartCollection(let raw):
            if let collection = SmartCollection(rawValue: raw) { SmartCollectionScreen(collection: collection) }
        case .replay:
            ReplayScreen()
        case .libraryShowAll(let browseId, let title):
            LibraryShowAllScreen(browseId: browseId, title: title)
        }
    }
}

/// The view for a sheet.
struct SheetDestination: View {
    let sheet: AppSheet

    var body: some View {
        switch sheet {
        case .songActions(let song):
            SongActionsSheet(song: song)
                .presentationDetents([.medium, .large])
        case .browseActions(let item):
            BrowseActionsSheet(item: item)
                .presentationDetents([.medium, .large])
        case .playlistPicker(let songs):
            PlaylistPickerSheet(songs: songs)
                .presentationDetents([.medium, .large])
        case .downloadManager:
            DownloadManagerSheet()
                .presentationDetents([.medium, .large])
        case .lyricsSources:
            LyricsSourcesSheet()
        case .lyricsProvider:
            LyricsProviderSheet()
                .presentationDetents([.medium, .large])
        case .lyricsOffset:
            LyricsOffsetSheet()
                .presentationDetents([.medium])
        case .playerAppearance:
            PlayerAppearanceSheet()
        case .lyricsStyle:
            LyricsAppearanceSheet()
        case .appearance:
            AppearanceSheet()
                .presentationDetents([.large])
        case .translationLanguage:
            TranslationLanguageSheet()
        case .profileSwitcher:
            ProfileSwitcher()
                .presentationDetents([.medium, .large])
        case .googleSignIn:
            // Android covers the whole app; a full-height sheet is the iOS form of an in-app
            // sign-in page, and swiping it down is the back gesture that closed Android's.
            GoogleSignInScreen()
                .presentationDetents([.large])
        case .partyInvite:
            NavigationStack { ListenTogetherScreen() }
        }
    }
}

/// Sheets share the theme's canvas; Now Playing (unthemed) draws its own over the artwork.
private struct SheetCanvas: ViewModifier {
    let themed: Bool
    func body(content: Content) -> some View {
        if themed { content.themedCanvas() } else { content }
    }
}

#if DEBUG
/// An invisible element a verify drive reads: `count=2 last=Added to 2 playlists`.
private struct NoticeProbe: View {
    @Environment(PlayerController.self) private var player

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityLabel("notices")
            .accessibilityIdentifier("notice.probe")
            .accessibilityValue("count=\(player.postedNotices.count) last=\(player.postedNotices.last ?? "")")
            .allowsHitTesting(false)
    }
}
#endif
