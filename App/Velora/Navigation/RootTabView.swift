import VeloraCore
import SwiftUI
import UIKit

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
        tabsWithBar
        .sheet(item: $router.sheet) { sheet in
            // The account switcher is glass: it must not get the page canvas painted behind it.
            presented(SheetDestination(sheet: sheet), canvas: sheet != .profileSwitcher)
        }
        // A song tapped while another plays: what was meant is asked, not assumed.
        .overlay { PlayChoiceCard(player: player) }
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
            case "settings", "appearance", "themes", "homeGallery", "playerGallery", "libraryGallery", "presets", "backgrounds", "packs", "studio", "fonts", "lyrics", "lockScreen", "terminal":
                router.open(.settings)
            case "profile": router.open(.profile, in: .library)
            case "appearanceSheet": router.present(.appearance)
            case "explore": router.select(.explore)
            case "radio": router.select(.radio)
            case "search": router.select(.search)
            case "library": router.select(.library)
            case "liked":
                if let item = LikedTile.item.asBrowseItem() { router.open(AppRoute.browse(item.browseId, seed: item), in: .library) }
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
    private func presented<Content: View>(_ content: Content, themed: Bool = true, canvas: Bool = true) -> some View {
        content
            .modifier(SheetCanvas(themed: themed && canvas))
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

    @AppStorage(LiquidBar.key) private var liquidBar = false

    private var tabsWithBar: some View {
        tabs.overlay(alignment: .bottom) {
            if !LiquidBar.isActive(liquidBar) {
                ZStack(alignment: .bottom) {
                    // Softens what shows between the mini player and the tab bar.
                    LinearGradient(colors: [.clear, Color(uiColor: .systemBackground).opacity(0.9)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 150)
                        .allowsHitTesting(false)
                        .ignoresSafeArea(edges: .bottom)
                    ClassicTabBar().chromeSqueeze()
                        .modifier(DockDrop())
                }
            }
        }
        // Mochy sets its type tight; Text inherits this unless it sets its own.
        .tracking(-0.4)
    }

    /// The tabs. With the Liquid Glass bar on, Search is its own button and scrolling shrinks the
    /// bar, with the mini player moving in between the two. Off, all four stay in one pill.
    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 26.1, *), liquidBar {
            TabView(selection: tabSelection) {
                ForEach(AppTab.shown) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        TabStack(tab: tab)
                    }
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .tabViewBottomAccessory(isEnabled: player.currentSong != nil) {
                AccessoryMiniPlayer(tab: router.selectedTab)
            }
        } else if #available(iOS 26.0, *) {
            TabView(selection: tabSelection) {
                ForEach(AppTab.shown) { tab in
                    // Search sits in the pill with the rest, as on Android: no separate search role.
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        TabStack(tab: tab)
                    }
                }
            }
            // All five stay put while scrolling.
            .tabBarMinimizeBehavior(.never)
        } else {
            TabView(selection: tabSelection) {
                ForEach(AppTab.shown) { tab in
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

/// Brings the dock down towards the bottom edge, except while the keyboard is up: then the dock rests on the keyboard's
/// top edge, and a drop would push its labels underneath it.
struct DockDrop: ViewModifier {
    @State private var keyboardUp = false

    func body(content: Content) -> some View {
        content
            .offset(y: keyboardUp ? 0 : TabStack.dockDrop)
            .animation(.easeOut(duration: 0.25), value: keyboardUp)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
    }
}

/// One tab: its root screen in a NavigationStack over the router's path for it, with the mini
/// player and the queue notice inset above the tab bar so every page scrolls clear of them.
struct TabStack: View {
    /// How far the mini player and the tab bar are brought down towards the bottom edge.
    static let dockDrop: CGFloat = 14

    let tab: AppTab
    @Environment(AppRouter.self) private var router
    @Environment(\.colorScheme) private var windowScheme
    @AppStorage(LiquidBar.key) private var liquidBar = false
    /// How tall the mini player, notice and tab bar are together, for pages to keep clear.
    @State private var accessoryHeight: CGFloat = 0
    /// Cards and the pages that open from them share this, so a page zooms out of its card.
    @Namespace private var zoomSpace

    /// Without the Liquid Glass bar, the tabs are our own pill, coloured like the mini player.
    private var classicBar: Bool { !LiquidBar.isActive(liquidBar) }

    var body: some View {
        NavigationStack(path: pathBinding) {
            root
                .modifier(BottomRoom(height: accessoryHeight))
                .toolbar(classicBar ? .hidden : .automatic, for: .tabBar)
                .themedCanvas()
                .appTopBar(TopBarPlacement(tab: tab, route: nil, path: router.path(for: tab)))
                .navigationDestination(for: AppRoute.self) { route in
                    RouteDestination(route: route)
                        .modifier(BottomRoom(height: accessoryHeight))
                        .toolbar(classicBar ? .hidden : .automatic, for: .tabBar)
                        .themedCanvas()
                        .appTopBar(TopBarPlacement(tab: tab, route: route, path: router.path(for: tab)))
                        .modifier(LayoutScheme(scheme: layoutScheme == nil ? nil : windowScheme))
                        .modifier(ZoomArrival(id: route.zoomSourceID, space: zoomSpace))
                }
        }
        .environment(\.zoomSpace, zoomSpace)
        // Only with Layout colours on: the Home or Library layout's designed scheme, navigation bar
        // included; pages pushed from it keep the window's. Off (the default) pins nothing.
        .modifier(LayoutScheme(scheme: layoutScheme))
        // Switching to a tab brings it in softly, on the first visit as on every other.
        .modifier(TabArrival(selected: router.selectedTab == tab))
        // The global background, behind the stack (the tab view's own container is opaque and cannot
        // be cleared on iOS). Still, so every tab's copy is the same picture.
        .background {
            if AppearanceStore.shared.background.isGlobal { GlobalBackdrop(background: AppearanceStore.shared.background) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomAccessory(tab: tab)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { accessoryHeight = $0 }
                // The dock sits closer to the bottom edge: the home indicator's room is more than it needs.
                .modifier(DockDrop())
        }
    }

    /// The scheme the tab's layout pins, with Layout colours on.
    private var layoutScheme: ColorScheme? {
        switch tab {
        case .home: AppearanceStore.shared.homeStyle.scheme
        case .library: AppearanceStore.shared.libraryAppearance.scheme
        case .explore, .radio, .search: nil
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
        case .radio: RadioScreen()
        case .library: LibraryScreen()
        case .search: SearchScreen()
        }
    }
}

/// Empty room at the bottom of a page, so its last row scrolls clear of the accessory. It has to be
/// inside the NavigationStack: an inset put around the stack does not reach the pages' scroll views.
private struct BottomRoom: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: height)
                .allowsHitTesting(false)
        }
    }
}

/// The queue notice and the mini player, stacked above the tab bar.
private struct BottomAccessory: View {
    let tab: AppTab
    @Environment(PlayerController.self) private var player
    @AppStorage(LiquidBar.key) private var liquidBar = false

    /// With the Liquid Glass bar the tab view holds the mini player itself.
    private var classicBar: Bool { !LiquidBar.isActive(liquidBar) }
    private var showsMiniPlayer: Bool { classicBar && player.currentSong != nil }
    private var terminal: TerminalKit? { classicBar ? TerminalKit.bars : nil }

    var body: some View {
        VStack(spacing: 8) {
            if let notice = player.notice {
                QueueNoticeView(notice: notice)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice.id) {
                        try? await Task.sleep(for: .seconds(2.5))
                        guard player.notice?.id == notice.id else { return }
                        withAnimation(Motion.ease) { player.notice = nil }
                    }
            }
            if showsMiniPlayer {
                MiniPlayer(tab: tab)
                    .chromeSqueeze()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if classicBar {
                // Room for the bar the root draws.
                ClassicTabBar().hidden()
            }
        }
        .padding(.bottom, classicBar || player.notice == nil ? 0 : 8)
        // Square bars leave gaps a page would show through: the screen colour fills them.
        .padding(.top, terminal == nil ? 0 : 8)
        .background {
            if let terminal { terminal.screen.ignoresSafeArea(edges: .bottom) }
        }
        .animation(Motion.settle, value: player.notice?.id)
        .animation(Motion.settle, value: player.currentSong == nil)
    }
}

/// The five tabs in one pill, as the Android app draws them. There is one on screen, over the tab
/// view; each tab only holds room for it. So switching pages never rebuilds it, and the highlight
/// glides from where it was.
private struct ClassicTabBar: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Android's `GlassSpring`: damping 0.72, stiffness 320.
    private var glide: Animation? { reduceMotion ? nil : Motion.lively }

    /// Follows the router a beat behind, so it can glide while the page itself changes at once.
    @State private var highlight: AppTab?
    @Environment(\.appearanceTheme) private var theme
    /// Dot Matrix marks the open tab in its red.
    private var selectedInk: Color { AppearanceStore.shared.homeStyle.line == .dot ? theme.accentColor : .primary }

    private var highlighted: AppTab { highlight ?? router.selectedTab }

    private var highlightIndex: CGFloat {
        CGFloat(AppTab.shown.firstIndex(of: highlighted) ?? 0)
    }

    /// Pages swap outright, as on Android: iOS would otherwise fade one through the other.
    private func select(_ tab: AppTab) {
        // The fade is UIKit's, so it is switched off there, just for this change. The highlight
        // is SwiftUI's and still glides.
        UIView.setAnimationsEnabled(false)
        router.select(tab)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { UIView.setAnimationsEnabled(true) }
    }

    var body: some View {
        // A terminal Home layout turns the pill into a square box with a block cursor.
        let terminal = TerminalKit.bars
        let shape = terminal == nil ? AnyShape(Capsule(style: .continuous)) : AnyShape(Rectangle())
        return HStack(spacing: 0) {
            ForEach(AppTab.shown) { tab in
                let selected = highlighted == tab
                Button {
                    if router.selectedTab != tab { Haptics.shared.play(.select) }
                    select(tab)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 20, weight: .semibold))
                            .scaleEffect(selected ? 1.08 : 1)
                            .frame(height: 24)
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold, design: terminal == nil ? .default : .monospaced))
                            .textCase(terminal == nil ? nil : .uppercase)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(terminal.map { selected ? $0.screen : $0.dim }
                                     ?? (selected ? selectedInk : Color.secondary))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(NoPressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("tab.\(tab.rawValue)")
            }
        }
        .background {
            GeometryReader { proxy in
                let width = proxy.size.width / CGFloat(AppTab.shown.count)
                TabHighlight(position: highlightIndex, target: highlightIndex, width: width,
                             shape: shape, fill: terminal?.accent ?? Color.primary.opacity(0.13))
            }
        }
        .padding(terminal?.border == .double ? 6 : 4)
        .modifier(TabBarSurface(terminal: terminal))
        .padding(.horizontal, AppTheme.gutter)
        // Four tabs sit closer together than five did: the pill is narrower than the screen.
        .frame(maxWidth: min(AppTheme.floatingBarMaxWidth, 340))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear { highlight = router.selectedTab }
        .onChange(of: router.selectedTab) { _, tab in
            withAnimation(glide) { highlight = tab }
        }
    }
}

/// The one highlight that travels between the tabs, drawn out along its path while it is still
/// behind where it is going.
private struct TabHighlight: View, Animatable {
    /// In tabs from the left; animated towards `target`.
    var position: CGFloat
    let target: CGFloat
    let width: CGFloat
    let shape: AnyShape
    let fill: Color

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let lag = min(abs(target - position), 1)
        shape
            .fill(fill)
            .frame(width: width)
            .scaleEffect(x: 1 + lag * 0.16, y: 1 - lag * 0.08)
            .offset(x: width * position)
    }
}

/// The frosted pill, or the terminal look's solid box and frame.
private struct TabBarSurface: ViewModifier {
    let terminal: TerminalKit?

    func body(content: Content) -> some View {
        if let terminal {
            content
                .background(Rectangle().fill(terminal.isLight ? terminal.paper : terminal.screen))
                .overlay {
                    // Unix Minimal draws no frames: a rule along the top is enough.
                    if terminal.border == .none {
                        Rectangle().fill(terminal.faint).frame(height: 1).frame(maxHeight: .infinity, alignment: .top)
                    } else {
                        TerminalFrame(kit: terminal)
                    }
                }
        } else {
            content.modifier(PillSurface(shape: Capsule(style: .continuous)))
        }
    }
}

/// A tab does nothing under the finger: the highlight is the response.
private struct NoPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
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
        case .pickPage(let seed):
            PickPageScreen(seed: seed)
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
        case .watchOnYouTube(let videoId, let title, let start):
            YouTubeWatchSheet(videoId: videoId, title: title, startSeconds: start)
                .presentationDetents([.large])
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


/// The small "Play now / Play next / Add to queue" card shown when a song is tapped while another
/// plays. Drawn by hand rather than as a system dialog, which is much larger than the question.
private struct PlayChoiceCard: View {
    let player: PlayerController

    var body: some View {
        ZStack {
            if let choice = player.pendingChoice {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }
                    .transition(.opacity)
                VStack(spacing: 0) {
                    Text(choice.song.title)
                        .font(.inter(14, .semibold, relativeTo: .subheadline))
                        .lineLimit(1)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 8)
                    row("Play now", symbol: "play.fill") {
                        player.play(choice.songs, startAt: choice.index, source: choice.source)
                    }
                    row("Play next", symbol: "text.insert") { player.playNext([choice.song]) }
                    row("Add to queue", symbol: "text.append") { player.addToQueue([choice.song]) }
                }
                .frame(width: 240)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.12)) }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: player.pendingChoice?.id)
    }

    private func dismiss() { player.pendingChoice = nil }

    private func row(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 18)
                Text(title).font(.inter(14, .regular, relativeTo: .subheadline))
                Spacer(minLength: 0)
            }
            .foregroundStyle(.tint)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { Divider().opacity(0.35) }
    }
}
