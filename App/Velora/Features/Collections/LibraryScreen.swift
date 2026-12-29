import VeloraCore
import Downloads
import InnerTube
import Replay
import SwiftUI

/// The Library tab (ports ui/screens/LibraryScreen.kt, placed the way MainActivity.kt places it).
///
/// Top to bottom, as on Android: the page title; Replay — its headline cards once there is
/// listening to show, a single banner before that; the On device shelf (Downloads, Local music,
/// WebDAV, SMB, then every playlist downloaded whole); and then, signed out, the sign-in prompt —
/// or, signed in, the account's shelves: Playlists (always drawn, led by the New playlist tile,
/// pinned playlists first — Liked Music is one of its cards), Albums, Artists, Subscriptions… Each
/// row stops at five cards with "Show all" opening the rest as a grid. Holding a card opens its
/// menu; pull to refresh fetches the feed again. The History button, the download manager and the
/// account photo are the shared top bar's (Features/Account).
struct LibraryScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    @State private var query = ""
    @State private var filter: LibraryFilter = .all

    private var narrowed: Bool { filter != .all || !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private var store: CollectionsStore { CollectionsStore.shared(for: model) }

    var body: some View {
        let store = store
        let terminal = AppearanceStore.shared.libraryAppearance.terminalLook.map { TerminalKit.paired($0) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let terminal {
                    Text(">_ " + L10n.library.uppercased())
                        .font(terminal.font(.title2, .bold))
                        .foregroundStyle(terminal.accent)
                        .padding(.horizontal, CollectionsMetrics.gutter)
                        .padding(.vertical, 10)
                        .accessibilityAddTraits(.isHeader)
                }
                LibrarySearchField(text: $query)
                LibraryChipRow(filter: $filter, open: { model.router.open($0) })
                if narrowed {
                    filtered(store: store)
                } else {
                ReplayEntry(cards: store.replayCards, holder: store.service.accountName,
                            memberSince: store.replayMemberSince) { _ in
                    // Android opens Replay at the tapped card's chart (the banner: the intro). The
                    // shell's route carries no landing page yet — requested change in the
                    // Collections report: `.replay(landing: page)`.
                    model.router.open(.replay)
                }
                // The Replay cards keep their art, drained to the screen's one colour.
                .grayscale(terminal == nil ? 0 : 1)
                .colorMultiply(terminal.map { $0.isLight ? .white : $0.accent } ?? .white)
                // YouTube Music's own "Your Recaps", straight under our listening cards.
                if case .success(let page) = store.library {
                    ForEach(Self.leadShelves(in: page), id: \.title) { shelf in
                        LibraryGridShelf(shelf: shelf, onOpen: open, onLongPress: longPress) { showAll(shelf) }
                    }
                }
                LibraryTilesGrid(page: { if case .success(let page) = store.library { return page } else { return nil } }(),
                                 open: { model.router.open($0) }, showAll: showAll)
                SmartCollectionsShelf()
                let onDevice = LibraryShelves.onDevice(settings: settings, downloadedPlaylists: store.service.downloadedPlaylists)
                LibraryGridShelf(shelf: onDevice, onOpen: open, onLongPress: longPress) {
                    showAll(onDevice)
                }
                if !store.service.isSignedIn {
                    MessageState(message: L10n.librarySignInDescription, actionLabel: L10n.signIn) {
                        model.router.present(.googleSignIn)
                    }
                } else {
                    switch store.library {
                    case .loading:
                        ForEach(0..<3, id: \.self) { _ in ShelfSkeleton().padding(.bottom, 26) }
                    case .error(let message):
                        MessageState(message: message, actionLabel: L10n.retry) {
                            Task { await store.loadLibrary() }
                        }
                    case .success(let page):
                        accountShelves(page)
                    }
                }
                }
            }
        }
        .collectionsListBottomInset()
        .background { LibraryBackdrop(layout: AppearanceStore.shared.libraryAppearance) }
        .navigationTitle(L10n.library)
        .modifier(TerminalPage(kit: terminal))
        .environment(\.cardLine, AppearanceStore.shared.libraryAppearance.line)
        .refreshable {
            async let replay: Void = store.loadReplay()
            if store.service.isSignedIn { await store.refreshLibrary() }
            await replay
        }
        .task(id: store.service.listenerKey) {
            await store.loadLibraryIfNeeded()
            await store.libraryShown()
        }
        .task { await store.loadReplay() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.library")
    }

    /// The shelves a chip or a search leaves: the same cards, fewer of them.
    @ViewBuilder
    private func filtered(store: CollectionsStore) -> some View {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        var shelves: [HomeShelf] = []
        let _ = {
            let onDevice = LibraryShelves.onDevice(settings: settings, downloadedPlaylists: store.service.downloadedPlaylists)
            var all = [onDevice]
            if case .success(let page) = store.library { all += page.shelves }
            shelves = all.filter { shelf in
                switch filter {
                case .all: true
                case .onDevice: shelf.title == onDevice.title
                case .playlists: shelf.title == YTMusicRepository.playlistsShelfTitle
                case .albums: shelf.title == "Albums"
                case .artists: shelf.title == "Artists"
                }
            }.map { shelf in
                needle.isEmpty ? shelf : HomeShelf(title: shelf.title, items: shelf.items.filter {
                    $0.title.lowercased().contains(needle) || ($0.subtitle ?? "").lowercased().contains(needle)
                })
            }.filter { !$0.items.isEmpty }
        }()
        if shelves.isEmpty {
            if case .loading = store.library, store.service.isSignedIn {
                VStack(spacing: 24) { ShelfSkeleton(); ShelfSkeleton() }.padding(.top, 16)
            } else {
                Text(needle.isEmpty ? "Nothing here yet" : "No matches for \u{201C}\(query)\u{201D}")
                    .font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(.top, 50)
            }
        } else {
            ForEach(shelves, id: \.title) { shelf in
                LibraryGridShelf(shelf: shelf, onOpen: open, onLongPress: longPress) { showAll(shelf) }
            }
        }
    }

    /// What leads the Library under the listening cards, as in the YouTube Music app: the recaps,
    /// YouTube Music's own playlists, what was played lately, then the artists.
    static func leadShelves(in page: LibraryPage) -> [HomeShelf] {
        let wanted: [(String) -> Bool] = [
            { $0.localizedCaseInsensitiveContains("recap") },
            { $0 == YTMusicRepository.youTubeMusicPlaylistsTitle },
            { $0 == YTMusicRepository.libraryRecentTitle },
            { $0 == "Artists" },
        ]
        return wanted.compactMap { match in page.shelves.first { match($0.title) && !$0.items.isEmpty } }
    }

    @ViewBuilder
    private func accountShelves(_ page: LibraryPage) -> some View {
        let pinned = settings.pinnedPlaylists
        let playlistsTitle = YTMusicRepository.playlistsShelfTitle
        // A fresh account has no Playlists shelf at all — and is the one most in need of the tile
        // that makes one, so the row is drawn either way.
        if !page.shelves.contains(where: { $0.title == playlistsTitle }) {
            let empty = HomeShelf(title: playlistsTitle, items: [])
            playlistShelf(empty, pinned: pinned)
        }
        ForEach(Array(page.shelves.enumerated()), id: \.element.title) { _, shelf in
            if Self.leadShelves(in: page).contains(shelf) {
                EmptyView()  // already drawn under the listening cards
            } else if shelf.title == playlistsTitle {
                playlistShelf(shelf.pinnedFirst(pinned), pinned: pinned)
            } else {
                LibraryGridShelf(shelf: shelf, onOpen: open, onLongPress: longPress) { showAll(shelf) }
            }
        }
    }

    /// The one shelf that can be written to: it leads with the tile that creates a playlist.
    private func playlistShelf(_ shelf: HomeShelf, pinned: [String]) -> some View {
        LibraryGridShelf(shelf: shelf, pinned: pinned, onOpen: open, onLongPress: longPress, leading: {
            NewShelfCard(label: L10n.newPlaylist, subtitle: L10n.savedToYoutubeMusic) {
                model.router.present(.playlistPicker([]))
            }
        }, onShowAll: { showAll(shelf) })
    }

    private func open(_ item: ShelfItem) {
        guard let browse = item.asBrowseItem() else { return }
        model.router.open(AppRoute.browse(browse.browseId, seed: browse))
    }

    /// Holding a card (MainActivity's `onBrowseLongPress`): the album or playlist menu. An artist is a
    /// selection of work rather than a running order, so holding one does nothing.
    private func longPress(_ item: ShelfItem) {
        guard let browse = item.asBrowseItem(), browse.type != .artist, browse.browseId != LocalBrowseID.offlineBackup else { return }
        Haptics.shared.play(.tap)
        model.router.present(.browseActions(browse))
    }

    private func showAll(_ shelf: HomeShelf) {
        model.router.open(.libraryShowAll(browseId: LibraryShelves.key(for: shelf), title: localizedLibraryShelfTitle(shelf.title)))
    }
}

/// Where the Library's shelves come from, shared with the "Show all" page.
enum LibraryShelves {
    /// "Show all" keys for the Library's own shelves; anything else a Show all page is handed is a
    /// real browse id (a Home shelf's "more").
    static let keyPrefix = "library:shelf:"

    static func key(for shelf: HomeShelf) -> String { keyPrefix + shelf.title }

    /// The On device shelf (LibraryScreen.kt): the two device folders, the two network shares
    /// (saying whether they are set up), then each playlist downloaded whole — billed with the
    /// credit it was downloaded with, which is also what its page reads its header from.
    @MainActor
    static func onDevice(settings: AppSettings, downloadedPlaylists: [SavedCollection]) -> HomeShelf {
        let remotes: [ShelfItem] = [
            ShelfItem(title: L10n.webdav, subtitle: settings.webdavUrl.isEmpty ? L10n.webdavNotConfigured : L10n.webdavSubtitle,
                      thumbnailUrl: nil, videoId: nil, browseId: LocalBrowseID.webDAV),
            ShelfItem(title: L10n.smb, subtitle: settings.smbHost.isEmpty || settings.smbShare.isEmpty ? L10n.smbNotConfigured : L10n.smbSubtitle,
                      thumbnailUrl: nil, videoId: nil, browseId: LocalBrowseID.smb),
        ]
        let playlists = downloadedPlaylists.map { playlist in
            ShelfItem(title: playlist.title, subtitle: playlist.subtitle.isEmpty ? L10n.downloadedPlaylist : playlist.subtitle,
                      thumbnailUrl: playlist.thumbnailUrl, videoId: nil, browseId: LocalBrowseID.playlistPrefix + playlist.id)
        }
        return HomeShelf(title: L10n.onDevice, items: [
            ShelfItem(title: L10n.downloads, subtitle: L10n.downloadedSongs, thumbnailUrl: nil, videoId: nil, browseId: LocalBrowseID.downloads),
            ShelfItem(title: L10n.localMusic, subtitle: L10n.audioFilesOnDevice, thumbnailUrl: nil, videoId: nil, browseId: LocalBrowseID.all),
            ShelfItem(title: DownloadsText.offlineBackup, subtitle: DownloadsText.offlineBackupSubtitle, thumbnailUrl: nil, videoId: nil,
                      browseId: LocalBrowseID.offlineBackup),
        ] + remotes + playlists)
    }
}

/// A Library shelf (LibraryScreen.kt's LibraryGridShelf): the heading with "Show all" when more
/// than five slots' worth is there, and a sideways row of at most five cards — a leading card
/// counting against the cap.
struct LibraryGridShelf<Leading: View>: View {
    let shelf: HomeShelf
    var pinned: [String] = []
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void
    let leading: Leading?
    let onShowAll: () -> Void

    private func card(_ item: ShelfItem, width: CGFloat?, aspect: CGFloat = 1, corner: CGFloat = 12) -> some View {
        LibraryShelfCard(item: item, width: width, isPinned: item.browseId.map(pinned.contains) ?? false, aspect: aspect, corner: corner)
            .onTapGesture { onOpen(item) }
            .onLongPressGesture(minimumDuration: 0.4) { onLongPress(item) }
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("libraryCard")
    }

    init(shelf: HomeShelf, pinned: [String] = [], onOpen: @escaping (ShelfItem) -> Void, onLongPress: @escaping (ShelfItem) -> Void,
         @ViewBuilder leading: () -> Leading, onShowAll: @escaping () -> Void) {
        self.shelf = shelf
        self.pinned = pinned
        self.onOpen = onOpen
        self.onLongPress = onLongPress
        self.leading = leading()
        self.onShowAll = onShowAll
    }

    /// The Library layout (presentation only: the same shelves, cards and actions).
    private var layout: LibraryAppearance { AppearanceStore.shared.libraryAppearance }

    var body: some View {
        let row = shelf.libraryRow(hasLeadingCard: leading != nil)
        VStack(alignment: .leading, spacing: 0) {
            CollectionsSectionHeader(title: localizedLibraryShelfTitle(shelf.title), subtitle: shelf.subtitle,
                                     onShowAll: row.showsShowAll ? onShowAll : nil)
            if let line = layout.line {
                if let leading { leading.padding(.horizontal, CollectionsMetrics.gutter).padding(.bottom, 8) }
                LineLibraryShelf(line: line, items: row.items, onOpen: onOpen, onLongPress: onLongPress)
            } else if layout.terminalLook != nil {
                if let leading { leading.padding(.horizontal, CollectionsMetrics.gutter).padding(.bottom, 8) }
                TerminalLibraryShelf(layout: layout, items: row.items, onOpen: onOpen, onLongPress: onLongPress)
            } else if layout == .index {
                // Index: the shelf as a dense numbered list, titles first.
                VStack(spacing: 0) {
                    if let leading { leading.padding(.horizontal, CollectionsMetrics.gutter).padding(.bottom, 8) }
                    ForEach(Array(row.items.enumerated()), id: \.offset) { rank, item in
                        HStack(spacing: 14) {
                            Text(String(format: "%02d", rank + 1))
                                .font(.system(size: 13, weight: .semibold, design: .monospaced)).fontDesign(.monospaced)
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .leading)
                                .accessibilityHidden(true)
                            LibraryShelfCard(item: item).cover
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(CollectionsType.title).lineLimit(1)
                                Text(item.subtitle).font(CollectionsType.bodySmall).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                                .flipsForRightToLeftLayoutDirection(true)
                        }
                        .padding(.vertical, 7)
                        .padding(.horizontal, CollectionsMetrics.gutter)
                        .contentShape(Rectangle())
                        .onTapGesture { onOpen(item) }
                        .onLongPressGesture(minimumDuration: 0.4) { onLongPress(item) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("libraryCard")
                    }
                }
            } else if layout == .mosaicFlow {
                // Mosaic Flow: artwork first, a tight grid edge to edge instead of a sideways row.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 4, alignment: .top)], alignment: .leading, spacing: 10) {
                    if let leading { leading }
                    ForEach(Array(row.items.enumerated()), id: \.offset) { _, item in
                        card(item, width: nil)
                    }
                }
                .padding(.horizontal, 4)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CollectionsMetrics.gridSpacing) {
                        if let leading { leading }
                        ForEach(Array(row.items.enumerated()), id: \.offset) { position, item in
                            if layout == .auroraGlass {
                                // Aurora Glass: each card a frosted tile over the aurora.
                                card(item, width: CollectionsMetrics.shelfCardWidth - 16)
                                    .padding(8)
                                    .glassSurface(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            } else if layout == .liquidGlass {
                                // Liquid Glass: clear glass with a still reflection on each card.
                                card(item, width: CollectionsMetrics.shelfCardWidth - 12, corner: 16)
                                    .padding(6)
                                    .glassSurface(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                                    .liquidSheen(in: RoundedRectangle(cornerRadius: 22, style: .continuous), strength: 0.7)
                            } else if layout == .posterWall {
                                // Poster Wall: tall one-sheets.
                                card(item, width: 124, aspect: 2.0 / 3, corner: 6)
                                    .shadow(color: .black.opacity(0.3), radius: 8, y: 5)
                            } else {
                                card(item, width: CollectionsMetrics.shelfCardWidth)
                            }
                        }
                    }
                    .padding(.horizontal, CollectionsMetrics.gutter)
                }
                .scrollClipDisabled()
            }
        }
        .padding(.bottom, 26)
        // A container, so the heading's Show all and the cards keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("libraryShelf")
    }
}

extension LibraryGridShelf where Leading == EmptyView {
    init(shelf: HomeShelf, pinned: [String] = [], onOpen: @escaping (ShelfItem) -> Void, onLongPress: @escaping (ShelfItem) -> Void,
         onShowAll: @escaping () -> Void) {
        self.shelf = shelf
        self.pinned = pinned
        self.onOpen = onOpen
        self.onLongPress = onLongPress
        self.leading = nil
        self.onShowAll = onShowAll
    }
}

/// The Library layout's canvas: the aurora for Aurora Glass. Following the theme, the aurora rests
/// on the theme's canvas (softer on light themes) and Mosaic Flow is the theme's canvas; with Layout
/// colours on, both take their designed near-black.
private struct LibraryBackdrop: View {
    let layout: LibraryAppearance
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.globalBackgroundActive) private var global

    var body: some View {
        let owns = layout.scheme != nil
        let base = owns ? RGB(hex: layout == .auroraGlass ? 0x050814 : 0x050505).color
            : global ? Color.clear : (theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor)
        Group {
            switch layout {
            case .standard, .index: Color.clear
            case .dotIndex, .cardStacks: Color.clear
            case .directoryTree, .sortableTable, .desktopFolders:
                ZStack {
                    TerminalKit.paired(layout.terminalLook ?? .matrix).screen
                    if AppearanceStore.shared.terminal.scanlines { TerminalScanlines() }
                }
            case .liquidGlass:
                RadialGradient(colors: [theme.accentColor.opacity(0.22), .clear], center: .topTrailing, startRadius: 0, endRadius: 520)
                    .background(base)
            case .posterWall:
                LinearGradient(colors: [theme.accentColor.opacity(0.16), .clear], startPoint: .top, endPoint: .center)
                    .background(base)
            case .auroraGlass:
                // Its designed violet and sky only with Layout colours on; otherwise the theme's accent.
                LivingAurora(colors: owns
                                 ? [theme.accentColor, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color, RGB(hex: 0xF472B6).color]
                                 : [theme.accentColor, theme.accent.scaled(0.6, lift: 0.2).color, theme.accentColor.opacity(0.5),
                                    theme.accent.scaled(0.8, lift: 0.35).color],
                             base: base)
                    .opacity(!owns && colorScheme == .light ? 0.45 : 1)
                    .background(base)
            case .mosaicFlow: base
            }
        }
        // Following the theme, kept out from under the top bar (see HomeStyleBackdrop).
        .ignoresSafeArea(edges: owns ? .all : [.horizontal, .bottom])
        .accessibilityHidden(true)
    }
}

/// Switches the Library layout in place.
struct LibraryLayoutSwitcher: View {
    @Bindable var appearance: AppearanceStore

    var body: some View {
        Menu {
            Picker("Library layout", selection: $appearance.libraryAppearance.animation(Motion.expand)) {
                ForEach(LibraryAppearance.allCases) { layout in
                    Label(layout.title, systemImage: layout.symbol).tag(layout)
                }
            }
        } label: {
            Image(systemName: appearance.libraryAppearance.symbol)
        }
        .accessibilityLabel("Library layout, \(appearance.libraryAppearance.title)")
        .accessibilityIdentifier("library.layoutSwitcher")
    }
}

/// VELORA's pinned row, restored at the top of the Library: Profile with the listening dashboard,
/// History and Local Files. Each opens this app's own page; none shows a number it doesn't have.
private struct LibraryPinnedRow: View {
    let open: (AppRoute) -> Void
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Button { open(.profile) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "chart.bar.xaxis").font(.title2).foregroundStyle(theme.accentColor)
                    Spacer(minLength: 0)
                    Text("Profile & stats").displayFont(20, weight: .semibold).foregroundStyle(.primary)
                    Text("Minutes, streaks, heatmap").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .padding(14)
                .themedCard(in: RoundedRectangle(cornerRadius: 20, style: .continuous), glow: true)
            }
            .accessibilityIdentifier("library.profile")
            VStack(spacing: 10) {
                pinned("History", "clock.arrow.circlepath", .history, "library.history")
                pinned("Local Files", "internaldrive", .localMusic, "library.local")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CollectionsMetrics.gutter)
        .padding(.top, 4)
        .padding(.bottom, 14)
    }

    private func pinned(_ title: String, _ symbol: String, _ route: AppRoute, _ id: String) -> some View {
        Button { open(route) } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(theme.accentColor).frame(width: 22)
                Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary).lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .padding(.horizontal, 12)
            .themedCard(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .accessibilityIdentifier(id)
    }
}
