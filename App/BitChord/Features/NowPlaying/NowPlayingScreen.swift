import BitChordCore
import Canvas
import ListenTogether
import Lyrics
import PlaybackPolicy
import PlaybackQueue
import SwiftUI
import Theming

/// The full player (ports ui/player/NowPlayingScreen.kt, PlayerControls.kt, PlayerDrawer.kt and
/// LandscapePlayer.kt).
///
/// Apple Music's Now Playing, closely: artwork that shrinks back while paused (or, with full-bleed
/// artwork on, the cover edge to edge dissolving into the backdrop), a hairline scrubber with the
/// quality badge between elapsed and remaining, oversized transport glyphs, the volume, and
/// lyrics / output / queue along the bottom. Lyrics and the queue open in place: the sleeve
/// collapses into a header and the panel takes its room. The backdrop is the artwork's own colours
/// as a mesh, crossfading on every track. A landscape window splits into two columns.
///
/// Swipe the artwork sideways to skip, down to close, up to open the queue.
struct NowPlayingScreen: View {
    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings

    /// Handed the app's lyrics up front, so the first frame already shows what is loaded rather
    /// than a stand-in's loading state.
    @State private var model = NowPlayingModel(restoring: AppSettings.shared.lastPlayerScreen,
                                               lyrics: AppModel.current?.currentLyrics)
    /// The pick mode and the card it makes. Shared with the lyrics panel through the environment so
    /// the rows, the bar under them and the deck that stands down all read one state.
    @State private var lyricsShare = LyricsShareController()

    var body: some View {
        @Bindable var model = model
        GeometryReader { proxy in
            ZStack {
                if let song = player.currentSong {
                    if NowPlayingLayout.isLandscape(proxy.size) {
                        LandscapePlayer(song: song, model: model, size: proxy.size)
                            .safeAreaPadding(proxy.safeAreaInsets)
                    } else {
                        PortraitPlayer(song: song, model: model, size: proxy.size, insets: proxy.safeAreaInsets)
                    }
                }
            }
            // The window is claimed above the stage's offset, because SwiftUI resolves a safe area
            // against where a view is drawn. The portrait player takes the insets as values and has
            // no safe area below this line: ignoring one from inside the offset re-laid the player
            // out as its sheet crossed the top inset, a one-frame jump of up to 27 pt in the artwork
            // and 9 pt in the title, wherever the finger was (measured from a screen recording). The landscape
            // player still reads them as padding, for now.
            .dockStage()
            .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        // The player is drawn dark whatever the theme: preferredColorScheme alone left its glass and
        // materials light under Light and Frost (theme audit), white text on light glass.
        .environment(\.colorScheme, .dark)
        // Capped where the fixed-height strips (caption, lyric line, credits) still hold their text;
        // the sheets presented from here are outside the cap and scale fully.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        // A container: without this the screen identifier lands on every child and hides theirs.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.nowPlaying")
        .accessibilityAction(.escape) { router.nowPlaying.close() }
        .sheet(item: $model.sheet) { sheet in
            sheetContent(sheet)
        }
        .environment(model.lyrics)
        .environment(lyricsShare)
        .onChange(of: router.sheet) { _, sheet in
            // A sheet the app asks for while the player is up (the song menu's "Add to playlist",
            // "Lyrics offset") would be presented under the player and never seen: it replaces the
            // player's own sheet instead, as it replaces the song menu everywhere else.
            guard let sheet else { return }
            router.sheet = nil
            model.sheet = .app(sheet)
        }
        .onChange(of: lyricsShare.request?.id) {
            // Share hands the passage over the moment it is confirmed: the sheet is drawn over the
            // panel, so backing out of it leaves the lyrics underneath exactly where they were.
            if lyricsShare.request != nil { model.sheet = .lyricsShare }
        }
        .onAppear {
            model.persistPane = { [settings] screen in settings.lastPlayerScreen = screen }
            router.nowPlaying.playerDidAppear()
        }
        // The lyrics were looked up when the track started (``CurrentTrackLyrics``, the app's);
        // the player only reads them, so reopening it finds them loaded.
        .onChange(of: ObjectIdentifier(app.currentLyrics), initial: true) {
            model.attachLyrics(app.currentLyrics)
        }
        .task(id: PlayerArtworkLoader.url(for: player.currentSong)) {
            await model.artwork.load(PlayerArtworkLoader.url(for: player.currentSong))
        }
        .task(id: meshKey) {
            let url = PlayerArtworkLoader.url(for: player.currentSong)
            if settings.legacyMeshGradient {
                await model.legacyPalette.load(url)
            } else {
                await model.mesh.load(url, trackID: player.currentSong?.videoId, artPixels: ArtworkSize.player)
            }
            await model.tint.load(url, artPixels: ArtworkSize.player)
        }
        .task(id: canvasKey) {
            await model.canvas.load(
                for: player.currentSong,
                allowed: canvasAllowed,
                spotifyFirst: settings.prioritizeSpotifyCanvas,
                lookup: app.canvas
            )
        }
        .task {
            // The route half of the pipeline, for the output caption and sheet, while the player
            // is up; and the party's badge, which changes about twice a party.
            let follow = AudioOutputStatus.shared.followAudioSession()
            defer { follow.cancel() }
            while !Task.isCancelled {
                let state = await app.party.state
                let badge = PlayerPartyBadge(
                    inParty: state.inParty,
                    members: state.members.count,
                    hostFirstName: PlayerPartyBadge.firstName(of: state.members.first(where: \.isHost)?.displayName)
                )
                if badge != model.party { model.party = badge }
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .onChange(of: player.currentSong?.id) {
            model.trackDidChange()
        }
        // Initial too: opened mid-track, the stream already playing is what an upgrade is judged
        // against.
        .onChange(of: player.currentStream, initial: true) { _, stream in
            model.streamDidChange(stream, entry: player.currentSong?.queueEntryId)
        }
        .onChange(of: model.panes.lyricsOpen, initial: true) { _, open in
            // Lyrics are read continuously: hold off the screen timeout while they're up.
            UIApplication.shared.isIdleTimerDisabled = open
            // A pick belongs to the panel and its bar: leaving the lyrics takes both away, and the
            // deck that stands down while picking comes back with the pane. Android gets the same
            // from its back handler, which is what a closed pane is here.
            if !open { lyricsShare.cancel() }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            router.nowPlaying.playerDidDisappear()
        }
        #if DEBUG
        .dockProbe()
        .task {
            // Screenshots and manual checks: `-nowPlayingOrientation landscape` turns the window
            // on its side (the simulator can't be rotated from the command line).
            // `-nowPlayingNerdStats` / `-nowPlayingFullBleed` are read through NowPlayingDebug and
            // never written to the settings: written, a drive's NO stayed saved after it.
            let arguments = UserDefaults.standard
            guard arguments.string(forKey: "nowPlayingOrientation") == "landscape" else { return }
            try? await Task.sleep(for: .seconds(1))
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
            for window in scene.windows {
                var controller = window.rootViewController
                while let next = controller {
                    next.setNeedsUpdateOfSupportedInterfaceOrientations()
                    controller = next.presentedViewController
                }
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        #endif
    }

    @ViewBuilder
    private func sheetContent(_ sheet: NowPlayingSheet) -> some View {
        switch sheet {
        case .output:
            AudioOutputSheet(
                accountName: app.accounts.activeProfile?.name,
                makePipeline: { AudioPipelineSheet.build(player: player, settings: settings) },
                isPlaying: player.isPlaying
            )
            .presentationDetents([.medium, .large])
            .presentationBackground(.ultraThinMaterial)
            .preferredColorScheme(.dark)
        case .pipeline:
            AudioPipelineSheet(pipeline: AudioPipelineSheet.build(player: player, settings: settings), isPlaying: player.isPlaying)
                .presentationDetents([.large])
                .presentationBackground(.ultraThinMaterial)
                .preferredColorScheme(.dark)
        case .songActions:
            if let song = player.currentSong {
                // The song menu knows it was opened from the player (the player is up and this is
                // its track) and adds the player's rows: versions, sleep timer, lyrics offset, log.
                SongActionsSheet(song: song)
                    .presentationDetents([.medium, .large])
            }
        case .lyricsProvider:
            LyricsProviderSheet()
                .environment(model.lyrics)
                .presentationDetents([.medium, .large])
        case .lyricsShare:
            if let request = lyricsShare.request {
                // Keyed to the passage: a second share is a new card, and the sheet's own state —
                // the picture, whether it is saved, whether it is a story — belongs to this one
                // (Android's `remember(request)`).
                LyricsShareSheet(request: request)
                    .id(request.id)
            }
        case .app(let sheet):
            SheetDestination(sheet: sheet)
        }
    }

    private var meshKey: String {
        "\(player.currentSong?.videoId ?? "")|\(player.currentSong?.thumbnailUrl ?? "")|\(settings.legacyMeshGradient)"
    }

    private var canvasAllowed: Bool {
        CanvasPolicy.isAllowed(animatedCanvas: settings.animatedCanvas, canvasOverCellular: settings.canvasOverCellular, network: app.network.status)
    }

    private var canvasKey: String {
        let song = player.currentSong
        return "\(song?.videoId ?? "")|\(song?.albumName ?? "")|\(canvasAllowed)|\(settings.prioritizeSpotifyCanvas)"
    }
}

// MARK: - Portrait

/// One tall column that is the player, the lyrics and the queue in turn.
private struct PortraitPlayer: View {
    let song: Song
    let model: NowPlayingModel
    let size: CGSize
    let insets: EdgeInsets

    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(LyricsShareController.self) private var lyricsShare: LyricsShareController?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Namespace private var namespace

    @State private var sleeveFrame: CGRect = .zero
    @State private var videoFullscreen = false
    /// Prism's resting look: after a while on a playing clip the big controls step aside and the
    /// clip fills the screen under the title, lyric line and progress. A touch brings them back.
    @State private var prismRest = false
    @State private var restTouches = 0
    @State private var clipSeen = false
    /// The player layout (presentation only: shape, backdrop and surfaces around the same player).
    private var appearance: AppearanceStore { .shared }
    private var style: PlayerStyle { appearance.playerStyle }
    /// The artwork shape chosen in Player Controls, when this layout allows it.
    private var presentation: ArtworkPresentation { appearance.artworkPresentation }
    /// Compact or spacious controls: the person's choice, else the layout's.
    private var deckCompact: Bool {
        if appearance.controlStyle == .compact { return true }
        switch appearance.controlDensity {
        case .compact: return true
        case .spacious: return false
        case .automatic: return style.deckCompact
        }
    }
    @State private var deckBase: CGFloat = 300
    /// The deck is still sliding away: Android's `mounted` in `SlidingPlayerDeck`.
    @State private var deckMounted = false
    @State private var dragAxis: Axis?
    /// True while each drag is alive. SwiftUI resets it even when the system cancels the drag and
    /// `onEnded` never runs.
    @GestureState private var artworkDragging = false
    @GestureState private var dismissDragging = false

    @Environment(\.appearanceTheme) private var pageTheme

    private static let space = "nowPlaying.portrait"
    private static let topStrip: CGFloat = 34

    var body: some View {
        let main = model.panes.pane == .main
        let moving = router.nowPlaying.isMoving
        let hero = router.nowPlaying.isBanner(live: heroMode)
        let restingNow = prismRest && main && hero
        // Idle: the clip runs on down behind the title, so the dark blur under it fades away.
        let bannerHeight = sleeveFrame == .zero ? 0
            : restingNow ? size.height * 0.94 : sleeveFrame.maxY + NowPlayingLayout.artTitleGap / 2
        let spread = self.spread
        let deckShown = model.panes.deckShown(picking: lyricsShare?.picking ?? false)
        // Immersive: only the artwork, until a tap (never under VoiceOver, which needs the controls).
        let immersive = appearance.immersivePlayer && main && !UIAccessibility.isVoiceOverRunning
        ZStack(alignment: .top) {
            backdrop(main: main, seam: hero ? bannerHeight : 0)
                .dockFade()
            if hero, bannerHeight > 0 {
                PlayerHeroBanner(
                    image: artworkImage,
                    canvas: main ? model.canvas.canvas : nil,
                    isPlaying: player.isPlaying,
                    pausedForTransition: moving,
                    onCanvasRendered: { model.canvas.rendered = $0 },
                    onCanvasFrame: canvasFrameHandler(main: main)
                )
                .docked(
                    open: CGRect(x: 0, y: 0, width: size.width, height: bannerHeight),
                    shape: ArtworkShape(corner: 0, castsShadow: false, dissolves: true)
                )
                .opacity(main ? 1 : 0)
                .animation(NowPlayingMotion.collapse, value: main)
                // A swipe to change song carries the whole picture with the finger.
                .offset(x: main ? model.swipeTranslation : 0)
                // Under the handle and the scrim until the player has faded out, then over it: raised
                // as soon as the sheet moved, the handle, the caption and the scrim vanished at once
                // and came back on landing. A zIndex change keeps the view, so the clip's player
                // layer survives the flip.
                .zIndex(router.nowPlaying.bannerOverPlayer ? 3 : 1)
                // The song it would change to, arriving beside it edge to edge.
                if main, model.swipeTranslation != 0,
                   let incoming = player.neighbourSong(forward: SongSwipe.isForward(model.swipeTranslation, rightToLeft: layoutDirection == .rightToLeft)) {
                    let direction: CGFloat = model.swipeTranslation < 0 ? -1 : 1
                    ArtworkImage(song: incoming, pixels: ArtworkSize.player, cornerRadius: 0)
                        .frame(width: size.width, height: bannerHeight)
                        .clipped()
                        .offset(x: model.swipeTranslation - direction * size.width)
                        .allowsHitTesting(false)
                        .zIndex(1)
                }
            }
            topScrim(main: main)
                .dockFade()
                .zIndex(2)
            VStack(spacing: 0) {
                PlayerTopStrip(
                    caption: settings.hideSongStatus ? nil : player.playingFrom?.caption,
                    captionVisible: main,
                    onCaption: openPlaybackOrigin,
                    onClose: { router.nowPlaying.close() },
                    onAppearance: { router.present(.playerAppearance) }
                )
                .gesture(dismissDrag)
                Group {
                    if main, let line = style.line {
                        LinePlayer(line: line, song: song, model: model)
                            // Pulled down, sideways or up from anywhere, like the artwork page.
                            .contentShape(Rectangle())
                            .gesture(artworkDrag)
                            .transition(.opacity)
                    } else if main, style == .arc {
                        ArcPlayer(song: song, image: artworkImage, model: model)
                            .padding(.horizontal, -NowPlayingLayout.gutter)
                            .contentShape(Rectangle())
                            .gesture(artworkDrag)
                            .transition(.opacity)
                    } else if main {
                        mainBlock()
                    } else {
                        panelBlock
                            .environment(\.colorScheme, paneScheme(main: main))
                    }
                }
                .frame(maxWidth: NowPlayingLayout.maxWidth)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, NowPlayingLayout.gutter)
                // Away while the lyrics are being read (``PlayerPaneState/deckShown(picking:)``).
                // A pick owns the screen: the transport is hidden for as long as it is on, and a
                // scroll that would reveal it is refused (see the panel's lower-half tap), so
                // nothing brings the player back under somebody choosing lines.
                // A design line has its own controls on its main page.
                if (deckShown || deckMounted) && !(style.drawsOwnPage && main) {
                    PlayerDeck(song: song, model: model, spread: spread, compact: deckCompact && main,
                               transportOnGlass: style.deckOnGlass && main, resting: prismRest && main)
                        // Soft Touch sculpts its keys unless another key style was chosen.
                        .environment(\.playerControlStyle, style == .softTouch && appearance.controlStyle == .classic ? .softTouch : appearance.controlStyle)
                        .environment(\.colorScheme, paneScheme(main: main))
                        .overlay(alignment: .top) {
                            if style.deckHairline && main { ChromeHairline().offset(y: -6) }
                        }
                        .frame(maxWidth: NowPlayingLayout.maxWidth)
                        .padding(.horizontal, NowPlayingLayout.gutter)
                        .padding(.top, 8)
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
                            let base = (height - spread).rounded()
                            if abs(base - deckBase) > 0.5 { deckBase = base }
                        }
                        // Back on the artwork with the deck away, it arrives at its full height and
                        // fades up instead: the sleeve sizes itself against the deck's room, and
                        // sliding the deck up under it squeezed the artwork over the whole trip.
                        // Slower than the slide, and linear: eased, it was nearly up within a few
                        // frames and read as simply being there (Android's PLAYER_DECK_FADE_IN_MS).
                        // Leaving, it stays in the layout until it has no height left, as Android's
                        // does. Removed at the start, it stopped taking room at once: the lyrics
                        // grew down under a deck still on screen.
                        .modifier(PlayerDeckReveal(reveal: deckShown ? 1 : 0))
                        .animation(NowPlayingMotion.collapse, value: deckShown)
                        .transition(.asymmetric(
                            insertion: main ? AnyTransition.opacity.animation(.linear(duration: 0.7)) : .playerDeckSlide,
                            removal: style.line != nil ? .opacity.animation(Motion.quick) : .identity
                        ))
                }
            }
            .padding(.top, insets.top)
            .padding(.bottom, max(insets.bottom, 12) + 4)
            .opacity(immersive ? 0 : 1)
            .allowsHitTesting(!immersive)
            .animation(Motion.ease, value: immersive)
            .simultaneousGesture(TapGesture().onEnded {
                if prismRest { withAnimation(Motion.emphasized) { prismRest = false } }
                restTouches += 1
            })
            .onChange(of: model.canvas.rendered) { _, on in if on { clipSeen = true } }
            .onChange(of: player.currentSong?.videoId) { _, _ in
                clipSeen = model.canvas.rendered
                prismRest = false
            }
            .task(id: "\(style == .cinematic && clipSeen)|\(restTouches)") {
                guard style == .cinematic, clipSeen else { prismRest = false; return }
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.6)) { prismRest = true }
            }
            .dockFade()
            .zIndex(2)
            if immersive {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { appearance.immersivePlayer = false }
                    .accessibilityElement()
                    .accessibilityLabel("Show controls")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("nowPlaying.showControls")
                    .zIndex(4)
            }
            // On the backdrop, under the banner and the artwork overlay: the artwork stays sharp, and
            // the handle and caption above it are cut by the same edge instead of being shaded.
            DockEdgeShade()
                .zIndex(0.5)
        }
        .coordinateSpace(.named(Self.space))
        // The one real artwork, drawn over the faded player and placed by the dock.
        .overlayPreferenceValue(ArtworkSlotKey.self) { slots in
            ZStack {
                artworkOverlay(slots, main: main, hero: hero)
                videoButtons(slots, main: main)
            }
        }
        .fullScreenCover(isPresented: $videoFullscreen) { FullscreenVideoView() }
        // Lyrics First opens on the lyrics and Queue Focus on the queue (when the layout is
        // chosen, and each time the player opens).
        .onChange(of: style, initial: true) { _, now in
            guard model.panes.pane == .main else { return }
            if now.opensLyrics {
                withAnimation(NowPlayingMotion.collapse) { model.panes.openLyrics() }
            } else if now.opensQueue {
                withAnimation(NowPlayingMotion.collapse) { model.panes.openQueue() }
            }
        }
        // Immersive ends with the player, and when the pane changes.
        .onDisappear { appearance.immersivePlayer = false }
        .onChange(of: model.panes.pane) { appearance.immersivePlayer = false }
        .onChange(of: heroMode, initial: true) { _, now in
            router.nowPlaying.reportBanner(now)
        }
        // A trip starting locks in the layout on screen at that moment.
        .onChange(of: router.nowPlaying.isMoving) { _, moving in
            if moving { router.nowPlaying.reportBanner(heroMode) }
        }
        .task(id: deckShown) {
            if deckShown {
                deckMounted = true
                return
            }
            try? await Task.sleep(for: .seconds(NowPlayingMotion.collapseDuration))
            if !Task.isCancelled { deckMounted = false }
        }
        .task(id: model.lyricsControlsIdleKey) {
            await model.hideLyricsControlsWhenIdle()
        }
        // Turned on with the deck away, VoiceOver would find no transport and no way to it.
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)) { _ in
            if UIAccessibility.isVoiceOverRunning { model.setLyricsControls(open: true) }
        }
        .onChange(of: artworkDragging) { _, now in
            if !now { cancelArtworkDrag() }
        }
        .onChange(of: dismissDragging) { _, now in
            if !now { router.nowPlaying.abandonHold(settlingOpen: true) }
        }
        // The banner settles — and stays settled — once the cover has loaded or the clip has
        // painted a frame (NowPlayingScreen.kt's `LaunchedEffect(art.loaded, canvasRendered)`).
        // Fed from both so a clip that drops out does not fold the banner back into the sleeve.
        .onChange(of: model.artwork.loaded, initial: true) { _, loaded in
            model.hero.settle(artworkLoaded: loaded, canvasRendered: model.canvas.rendered)
        }
        .onChange(of: model.canvas.rendered, initial: true) { _, rendered in
            model.hero.settle(artworkLoaded: model.artwork.loaded, canvasRendered: rendered)
        }
    }

    // MARK: Geometry

    /// Full-bleed is a phone idiom: on by setting, and only while the player fills its window.
    /// The banner also stays once it has settled for this track, so a clip dropping out does not
    /// flip the screen between the banner and the sleeve (NowPlayingScreen.kt's `heroT`).
    /// The current track's id while its picture is being watched, on the card.
    private var musicVideoId: String? {
        player.showsPicture ? player.currentSong?.videoId : nil
    }

    private var heroMode: Bool {
        musicVideoId == nil && model.hero.isHero(
            // Cinematic is the original player and keeps the Full-bleed setting; the other layouts
            // decide for themselves.
            fullBleedArtwork: style.fullBleed(presentation: presentation,
                                              cinematicSetting: NowPlayingDebug.flag("nowPlayingFullBleed", or: settings.fullBleedArtwork)),
            fillsWindow: NowPlayingLayout.fillsWindow(width: size.width),
            // The mini player's cover counts: the banner draws it until the player's own arrives.
            // A fresh player waiting on its own took a pull's first frame for a sleeve, flew the
            // square and swapped to the banner on landing.
            artworkLoaded: model.artwork.loaded || artworkImage != nil,
            canvasRendered: model.canvas.rendered
        )
    }

    /// Height the artwork block doesn't need, handed to the two gaps around the transport, where a
    /// tall screen should do its breathing — at most 48 pt, the rest back to the artwork.
    private var spread: CGFloat {
        let width = min(size.width - NowPlayingLayout.gutter * 2, NowPlayingLayout.maxWidth)
        let middle = size.height - Self.topStrip - deckBase - 8 - max(insets.bottom, 12) - 4 + insets.bottom
        let block = NowPlayingLayout.artTitleGap + NowPlayingLayout.headerHeight
        let wantArt = min(width, middle - block)
        let slack = max(middle - wantArt - block, 0)
        return (min(slack, 48) / 2).rounded(.down) * 2
    }

    // MARK: Backdrop

    /// A design line keeps its theme behind the lyrics and the queue, so a light theme needs dark
    /// ink there. Everywhere else the player stays dark.
    private func paneScheme(main: Bool) -> ColorScheme {
        !main && style.line != nil && !pageTheme.followsSystem && !pageTheme.isDark ? .light : .dark
    }

    @ViewBuilder
    private func backdrop(main: Bool, seam: CGFloat) -> some View {
        let url = PlayerArtworkLoader.url(for: song)
        ZStack {
            ArtworkMeshBackdropStyle.fallback.color
            if style.skipsMesh {
                // Essential OLED: true black, and the mesh is not rendered at all.
                Color.black
            } else if settings.legacyMeshGradient {
                PlayerLegacyMeshBackdrop(palette: model.legacyPalette.palette, trackKey: song.videoId, reduceMotion: reduceAnimation)
            } else {
                PlayerMeshBackdrop(
                    mesh: model.mesh.currentMesh(for: url),
                    seam: seam,
                    reduceBlur: settings.reduceDynamicBlur,
                    reduceMotion: reduceAnimation
                )
            }
            // Background intensity (Player Appearance): calms the artwork's colours toward black.
            Color.black.opacity((1 - appearance.playerBackdropIntensity) * 0.75)
            PlayerStyleBackdrop(style: style, artwork: song.thumbnailUrl, main: main)
            // Floating Glass Dock: one compact glass panel under the credits and the controls.
            if style.deckOnPanel {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
                    .environment(\.colorScheme, .dark)
                    .padding(.top, max(seam - 30, insets.top + 120))
                    .padding(.horizontal, 10)
                    .padding(.bottom, max(insets.bottom - 6, 8))
                    .opacity(main ? 1 : 0)
                    .animation(Motion.emphasized, value: main)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // The lyrics and the queue have no artwork edge to continue from, so they stand on
            // one blurred copy of the cover instead. Kept mounted; only its opacity changes.
            PlayerArtworkBlurBackdrop(url: url, palettes: app.palettes)
                .opacity(style.skipsMesh || (main && !style.standsOnBlur) ? 0 : 1)
                .animation(Motion.emphasized, value: main)
        }
    }

    /// The status bar always sits on light glyphs; this gradient gives them their contrast,
    /// following the cover's top band rather than flipping the glyphs per cover. A panel gets a
    /// modest floor.
    private func topScrim(main: Bool) -> some View {
        let luminance = model.tint.topBandLuminance(for: PlayerArtworkLoader.url(for: song))
        let base = StatusBarContrast.topBandScrimAlpha(artworkLuminance: luminance)
        let alpha = main ? base : max(base, 0.4)
        let stops = (0..<8).map { index -> Gradient.Stop in
            let progress = Double(index) / 7
            return Gradient.Stop(color: .black.opacity(alpha * pow(1 - progress, 1.5)), location: progress)
        }
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            .frame(height: insets.top + Self.topStrip)
            .allowsHitTesting(false)
            .animation(Motion.ease, value: alpha)
    }

    private var reduceAnimation: Bool { reduceMotion || settings.reduceAnimation }

    // MARK: Main block

    private func mainBlock() -> some View {
        GeometryReader { geo in
            let side = NowPlayingLayout.sleeveSide(width: geo.size.width, height: geo.size.height)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                sleeve(side: side)
                Spacer().frame(height: NowPlayingLayout.artTitleGap)
                PlayerCredits(song: song, model: model)
                    .songChangeBlur(song.videoId, radius: 10, rise: 10)
                    .matchedGeometryEffect(id: "credits", in: namespace)
                    // Idle: the title and artist settle down beside the lyric line.
                    .offset(y: prismRest ? 120 : 0)
                    .animation(.easeInOut(duration: 0.6), value: prismRest)
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .contentShape(Rectangle())
        .gesture(artworkDrag)
        .transition(.opacity)
    }

    /// The card's place in the layout. The artwork itself is drawn by ``artworkOverlay``.
    private func sleeve(side: CGFloat) -> some View {
        Color.clear
            .frame(width: side, height: side)
            .artworkSlot(.card)
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) { frame in
                if frame != sleeveFrame { sleeveFrame = frame }
            }
            .overlay(alignment: .bottom) { skipHint(side: side) }
            // What the layout sets in the rest of the slot: large type, the studio panel, or the
            // title over the banner.
            .overlay { PlayerSlotFill(style: style, song: song, side: side, presentation: presentation) }
    }

    /// The cover as the player shows it: its own, or the mini player's until that is in memory.
    private var artworkImage: UIImage? {
        model.artwork.image ?? PlayerArtworkLoader.standIn(for: song)
    }

    /// The sleeve (the card, or the thumb over a panel), once, above the player and outside its
    /// fade, and the stats on its foot. The banner is the sleeve's stand-in on the main pane.
    private func artworkOverlay(_ slots: [ArtworkSlot], main: Bool, hero: Bool) -> some View {
        let surface: ArtworkSurface = main ? .card : .thumb
        // A design line draws its own cover; this one only flies it to and from the mini player.
        let ownPage = main && style.drawsOwnPage
        return GeometryReader { proxy in
            if let slot = slots.last(where: { $0.surface == surface }) {
                let rect = main && !ownPage && musicVideoId != nil ? videoRect(proxy[slot.bounds], in: proxy.size) : proxy[slot.bounds]
                let image = artworkImage
                let pose = main && !hero && !ownPage ? ArtworkPose(
                    scale: PlayerArtworkPose.portraitScale(isPlaying: player.playWhenReady) * style.sleeveScale,
                    offset: CGSize(width: PlayerSkipSwipe.artworkOffset(translation: model.swipeTranslation) + style.sleeveShift(side: rect.width).width,
                                   height: -model.queuePull * 36 + style.sleeveShift(side: rect.height).height)
                ) : .rest
                ZStack {
                    // A design line's page draws its cover its own way (a grey record, a framed
                    // square): a plain copy flown up from the mini player visibly swapped on landing.
                    if !(main && hero), !(main && style.line != nil) {
                        PlayerSleeve(
                            image: image,
                            canvas: main && !ownPage ? model.canvas.canvas : nil,
                            isPlaying: player.isPlaying,
                            pausedForTransition: router.nowPlaying.isMoving || model.paneMoving,
                            onCanvasRendered: { model.canvas.rendered = $0 },
                            onCanvasFrame: canvasFrameHandler(main: true),
                            // One picture at a time: full screen has its own.
                            videoId: main && !ownPage && !videoFullscreen ? musicVideoId : nil
                        )
                        // A video keeps the plain card: a round or tilted sleeve would crop it.
                        .modifier(SleeveStyling(style: main && !ownPage && musicVideoId == nil ? style : .classic, isPlaying: player.isPlaying && !router.nowPlaying.isMoving))
                        .songChangeBlur(song.videoId)
                        // A video runs edge to edge from the top and melts into the page at its foot, as in Mochy.
                        .mask {
                            if main && !ownPage && musicVideoId != nil {
                                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                                               startPoint: .top, endPoint: .bottom)
                            } else {
                                Color.black
                            }
                        }
                        .docked(open: rect, shape: ArtworkShape(corner: ownPage || (main && musicVideoId != nil) ? 0 : main ? style.sleeveCorner(side: rect.width, presentation: presentation) : 6,
                                                                castsShadow: !ownPage && image != nil), pose: pose)
                        .opacity((ownPage && !router.nowPlaying.isMoving ? 0 : 1)
                                 * (main && !hero && !ownPage ? 1 - 0.6 * SongSwipe.progress(model.swipeTranslation, span: rect.width) : 1))
                        .animation(reduceAnimation ? nil : .spring(response: 0.55, dampingFraction: 0.62), value: player.playWhenReady)
                        .transition(.opacity)
                    }
                    // The song a swipe would change to, arriving from the far side as the old cover leaves.
                    if main, !hero, !ownPage, model.swipeTranslation != 0,
                       let incoming = player.neighbourSong(forward: SongSwipe.isForward(model.swipeTranslation, rightToLeft: layoutDirection == .rightToLeft)) {
                        let progress = SongSwipe.progress(model.swipeTranslation, span: rect.width)
                        let direction: CGFloat = model.swipeTranslation < 0 ? -1 : 1
                        ArtworkImage(song: incoming, pixels: ArtworkSize.player,
                                     cornerRadius: style.sleeveCorner(side: rect.width, presentation: presentation))
                            .frame(width: rect.width, height: rect.height)
                            .clipShape(RoundedRectangle(cornerRadius: style.sleeveCorner(side: rect.width, presentation: presentation), style: .continuous))
                            .scaleEffect(pose.scale * (0.9 + 0.1 * progress))
                            .offset(x: pose.offset.width - direction * (rect.width + Self.swipeGap), y: pose.offset.height)
                            .opacity(progress)
                            .position(x: rect.midX, y: rect.midY)
                    }
                    if main, NowPlayingDebug.flag("nowPlayingNerdStats", or: settings.showNerdStats) {
                        PlayerNerdStatsOverlay(
                            statsLine: PlayerNerdStatsText.line(PlayerQuality.snapshot(player: player)),
                            automixLine: PlayerNerdStatsText.automixLine(smartFadeEnabled: settings.smartFadeEnabled, inParty: model.party.inParty, song: song),
                            lockArt: app.currentCanvas.diagnostic
                        )
                        .frame(width: rect.width, height: rect.height, alignment: .bottom)
                        .scaleEffect(pose.scale)
                        .offset(pose.offset)
                        .position(x: rect.midX, y: rect.midY)
                        .dockStats()
                        .transition(.opacity)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// A video fills the player from the top edge to just below where the sleeve would end, edge to edge.
    private func videoRect(_ square: CGRect, in screen: CGSize) -> CGRect {
        CGRect(x: 0, y: 0, width: screen.width, height: square.maxY + 16)
    }

    /// Quality and full screen, in the video's top corner. Apart from the artwork overlay, which
    /// takes no touches.
    private func videoButtons(_ slots: [ArtworkSlot], main: Bool) -> some View {
        GeometryReader { proxy in
            if main, !style.drawsOwnPage, musicVideoId != nil, let slot = slots.last(where: { $0.surface == .card }) {
                let rect = videoRect(proxy[slot.bounds], in: proxy.size)
                VideoCornerButtons(fullscreen: false) { videoFullscreen = true }
                    .padding(.top, 64).padding(.trailing, 16)
                    .frame(width: rect.width, height: rect.height, alignment: .topTrailing)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
    }

    /// A glyph under the sleeve that fades in with the drag to say which way a release would skip.
    @ViewBuilder
    private func skipHint(side: CGFloat) -> some View {
        let travel = abs(model.swipeTranslation)
        // Only where there is no song to go to: otherwise the cover itself shows what is coming.
        if travel > 1, player.neighbourSong(forward: SongSwipe.isForward(model.swipeTranslation, rightToLeft: layoutDirection == .rightToLeft)) == nil {
            let towardsNext = PlayerSkipSwipe.outcome(translation: model.swipeTranslation > 0 ? PlayerSkipSwipe.threshold : -PlayerSkipSwipe.threshold,
                                                controlsLocked: false, rightToLeft: layoutDirection == .rightToLeft) == .next
            let enabled = towardsNext ? player.hasNext : player.hasPrevious
            Image(systemName: towardsNext ? "forward.fill" : "backward.fill")
                .font(.footnote)
                .foregroundStyle(.white)
                .opacity(min(travel / PlayerSkipSwipe.threshold, 1) * (enabled ? 0.85 : 0.3))
                .offset(y: NowPlayingLayout.artTitleGap / 2 + 8)
                .accessibilityHidden(true)
        }
    }

    // MARK: Panel block

    private var panelBlock: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Color.clear
                    .frame(width: NowPlayingLayout.thumbSize, height: NowPlayingLayout.thumbSize)
                    .artworkSlot(.thumb)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(NowPlayingMotion.collapse) { model.panes.showMain() } }
                    .accessibilityElement()
                    .accessibilityLabel(L10n.nowPlaying)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { withAnimation(NowPlayingMotion.collapse) { model.panes.showMain() } }
                    .accessibilityIdentifier("nowPlaying.thumbnail")
                PlayerCredits(song: song, model: model, compact: true)
                    .matchedGeometryEffect(id: "credits", in: namespace)
            }
            .frame(height: NowPlayingLayout.headerHeight)
            .padding(.top, 8)
            .contentShape(Rectangle())
            .gesture(dismissDrag)
            Group {
                if model.panes.lyricsOpen {
                    // Only the portrait player puts its deck away; the landscape one leaves the
                    // panel the defaults, controls always up, as Android's side panel does.
                    LyricsPanel()
                        .environment(\.lyricsPanelChrome, model.lyricsPanelChrome)
                } else {
                    QueuePanel()
                        .padding(.top, 8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The panel ends where the deck starts: the lyrics' loading skeleton (and a long list)
            // otherwise draws on over the scrubber and the transport. Top and bottom only: the
            // lyrics bleed sideways into the gutter (the bloom's room, Android's
            // bleedHorizontally), and a clip at the column cut the lit line's glow — and any
            // letter reaching past the edge — off on the left.
            .mask { Rectangle().padding(.horizontal, -NowPlayingLayout.gutter) }
            .transition(.asymmetric(
                // In just behind the sleeve's collapse; out at once, so the closed lyrics don't
                // linger over the artwork coming back (a 0.25 s wait both ways read as lag).
                insertion: .opacity.animation(Motion.fade.delay(0.1)),
                removal: .opacity.animation(Motion.quick)
            ))
        }
    }

    // MARK: Gestures

    /// Sideways skips (the sleeve follows, damped); down closes the player; up pulls the queue in.
    private var artworkDrag: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($artworkDragging) { _, state, _ in state = true }
            .onChanged { value in
                if dragAxis == nil {
                    dragAxis = abs(value.translation.width) > abs(value.translation.height) ? .horizontal : .vertical
                }
                switch dragAxis {
                case .horizontal:
                    let raw = value.translation.width
                    let forward = SongSwipe.isForward(raw, rightToLeft: layoutDirection == .rightToLeft)
                    model.swipeTranslation = SongSwipe.travel(raw, hasNeighbour: player.neighbourSong(forward: forward) != nil)
                case .vertical:
                    if value.translation.height > 0 {
                        router.nowPlaying.hold(offset: reach(value))
                        model.queuePull = 0
                    } else {
                        router.nowPlaying.hold(offset: 0)
                        model.queuePull = min(-value.translation.height / queueTravel, 1)
                    }
                case nil:
                    break
                }
            }
            .onEnded { value in
                defer { dragAxis = nil }
                switch dragAxis {
                case .horizontal:
                    endSwipe(value)
                case .vertical:
                    endVertical(value)
                case nil:
                    break
                }
            }
    }

    /// The handle strip and the collapsed header: down closes the player; nothing else.
    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .updating($dismissDragging) { _, state, _ in state = true }
            .onChanged { value in
                router.nowPlaying.hold(offset: max(reach(value), 0))
            }
            .onEnded { value in
                if PlayerVerticalDrag.outcome(translation: value.translation.height, predictedEnd: value.predictedEndTranslation.height, queueTravel: 0) == .dismiss {
                    router.nowPlaying.close(velocity: value.velocity.height)
                } else {
                    router.nowPlaying.open(velocity: value.velocity.height)
                }
            }
    }

    /// A drag down's travel, scaled so the finger at the window's bottom is the player closed.
    private func reach(_ value: DragGesture.Value) -> CGFloat {
        let dock = router.nowPlaying
        return PlayerDockMotion.reach(value.translation.height, from: value.startLocation.y, toward: dock.travel, travel: dock.travel)
    }

    /// The artwork drag died without `onEnded`: the player was held part-way and the card was
    /// mid-swipe. Settle both back to rest.
    private func cancelArtworkDrag() {
        guard dragAxis != nil else { return }
        dragAxis = nil
        withAnimation(Motion.lively) {
            model.swipeTranslation = 0
            model.queuePull = 0
        }
        router.nowPlaying.abandonHold(settlingOpen: true)
    }

    private var queueTravel: CGFloat {
        max(sleeveFrame.height - NowPlayingLayout.thumbSize, 1)
    }

    /// The gap between the leaving cover and the arriving one.
    private static let swipeGap: CGFloat = 24

    /// A release past the threshold, or a flick, glides the old cover out and the new one in, then
    /// changes the song with no jump; anything less eases back.
    private func endSwipe(_ value: DragGesture.Value) {
        let raw = value.translation.width
        let forward = SongSwipe.isForward(raw, rightToLeft: layoutDirection == .rightToLeft)
        let neighbour = player.neighbourSong(forward: forward)
        let commits = SongSwipe.commits(translation: raw, predictedEnd: value.predictedEndTranslation.width,
                                        threshold: PlayerSkipSwipe.threshold)
        let counted = commits ? (raw < 0 ? -1 : 1) * max(abs(raw), PlayerSkipSwipe.threshold) : raw
        let outcome = PlayerSkipSwipe.outcome(translation: counted, controlsLocked: player.controlsLocked,
                                              rightToLeft: layoutDirection == .rightToLeft)
        func perform() {
            switch outcome {
            case .next:
                Haptics.shared.play(.skipNext)
                player.next()
            case .previous:
                Haptics.shared.play(.skipPrevious)
                player.previous()
            case .blocked:
                player.notice = QueueNotice(message: L10n.listenTogetherHostOnlyNotice, symbol: nil)
            case .none:
                break
            }
        }
        // A full-bleed banner travels the screen's width; a sleeve its own width and the gap.
        let banner = router.nowPlaying.isBanner(live: heroMode)
        let glide = banner ? size.width : sleeveFrame.width + Self.swipeGap
        guard (outcome == .next || outcome == .previous), neighbour != nil, glide > 0 else {
            perform()
            withAnimation(Motion.lively) { model.swipeTranslation = 0 }
            return
        }
        withAnimation(.easeOut(duration: 0.18)) {
            model.swipeTranslation = (raw < 0 ? -1 : 1) * glide
        } completion: {
            perform()
            var instant = Transaction(animation: nil)
            instant.disablesAnimations = true
            withTransaction(instant) { model.swipeTranslation = 0 }
        }
    }

    private func endVertical(_ value: DragGesture.Value) {
        switch PlayerVerticalDrag.outcome(translation: value.translation.height, predictedEnd: value.predictedEndTranslation.height, queueTravel: queueTravel) {
        case .dismiss:
            router.nowPlaying.close(velocity: value.velocity.height)
        case .openQueue:
            Haptics.shared.play(.expand)
            withAnimation(NowPlayingMotion.collapse) {
                model.queuePull = 0
                model.panes.openQueue()
            }
        case .none:
            router.nowPlaying.open(velocity: value.velocity.height)
            withAnimation(Motion.settle) { model.queuePull = 0 }
        }
    }

    // MARK: Actions

    private func openPlaybackOrigin() {
        PlayerPlaybackOrigin.open(song: song, player: player, router: router, model: model)
    }

    /// Frames off a playing clip re-tint the mesh, while the mesh is what's on screen.
    private func canvasFrameHandler(main: Bool) -> ((ArtworkPixels) -> Void)? {
        guard main, !settings.legacyMeshGradient else { return nil }
        let mesh = model.mesh
        return { frame in Task { await mesh.receiveCanvasFrame(frame) } }
    }
}

// MARK: - Deck motion

private extension AnyTransition {
    /// The deck going and coming under the lyrics (Android's `SlidingPlayerDeck`).
    static var playerDeckSlide: AnyTransition {
        .modifier(active: PlayerDeckReveal(reveal: 0), identity: PlayerDeckReveal(reveal: 1))
    }
}

/// One value owns both the deck's pixels and the room it takes: the deck reports that share of its
/// natural height and is drawn from its top, so its top slides down off the foot of the screen
/// while the panel above takes the freed height in step. A slide alone kept the full height until
/// the last frame; a slide and a resize as two motions drifted apart.
private struct PlayerDeckReveal: ViewModifier, Animatable {
    var reveal: CGFloat

    var animatableData: CGFloat {
        get { reveal }
        set { reveal = newValue }
    }

    func body(content: Content) -> some View {
        let layout = PlayerDeckRevealLayout(reveal: reveal)
        return layout { content }
    }
}

private struct PlayerDeckRevealLayout: Layout {
    var reveal: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let deck = subviews.first else { return .zero }
        let size = deck.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: (size.height * min(max(reveal, 0), 1)).rounded())
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let deck = subviews.first else { return }
        let size = deck.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        // No translation of its own: the shrinking frame moves the deck's top.
        deck.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(size))
    }
}

/// Liquid Chrome's polished rule over the deck.
private struct ChromeHairline: View {
    var body: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.45), .white.opacity(0.15), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(height: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Launch-argument overrides for screenshots and verify drives (DEBUG only). They shadow a setting
/// for the run without saving anything.
enum NowPlayingDebug {
    static func flag(_ key: String, or setting: Bool) -> Bool {
        #if DEBUG
        let arguments = UserDefaults.standard
        if arguments.object(forKey: key) != nil { return arguments.bool(forKey: key) }
        #endif
        return setting
    }
}
