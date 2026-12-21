import BitChordCore
import SwiftUI
import Theming

// Ports ui/components/MiniPlayer.kt: the frosted bar above the tab bar. Play/pause, next, a
// horizontal swipe to change track, and a tap that opens Now Playing.

/// What a horizontal drag on the mini player does when it ends (Android's `miniPlayerTrackSwipe`):
/// left past the threshold is next, right is previous. Deciding on release means one long drag
/// never skips more than one track.
enum MiniPlayerSwipe: Hashable {
    case next
    case previous
    /// Past the threshold while a party host holds the controls: say so rather than skip.
    case blocked
    case none

    /// Android's `TRACK_SWIPE_THRESHOLD`.
    static let threshold: CGFloat = 72

    static func action(forTranslation dx: CGFloat, verticalTranslation dy: CGFloat = 0, locked: Bool, threshold: CGFloat = threshold) -> MiniPlayerSwipe {
        // A mostly vertical drag is someone scrolling the page behind the bar.
        guard abs(dx) > abs(dy) else { return .none }
        let crossed = dx <= -threshold || dx >= threshold
        if locked { return crossed ? .blocked : .none }
        if dx <= -threshold { return .next }
        if dx >= threshold { return .previous }
        return .none
    }
}

/// The Liquid Glass bar setting.
enum LiquidBar {
    static let key = "appearance.liquidTabBar"

    /// Whether the system's glass bar is in use: switched on, on an iOS that can hold the mini
    /// player in it.
    static func isActive(_ enabled: Bool) -> Bool {
        if #available(iOS 26.1, *) { return enabled }
        return false
    }
}

/// The one frosted pill the mini player and the tab bar share (as on Android): what scrolls under
/// it shows through, blurred, behind a light tint that keeps the type readable and a thin edge.
struct PillSurface<S: Shape>: ViewModifier {
    let shape: S
    private static var tint: Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0, alpha: 0.28) : UIColor(white: 1, alpha: 0.25) })
    }

    func body(content: Content) -> some View {
        content
            // The system material does the blur; under Reduce Transparency it turns solid by itself.
            .background {
                shape.fill(.ultraThinMaterial)
                shape.fill(Self.tint)
            }
            .clipShape(shape)
            .overlay { shape.stroke(Color.primary.opacity(0.14), lineWidth: 0.8).allowsHitTesting(false) }
            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
    }
}

/// The mini player inside the tab bar's own glass: full width above the tabs, or, once the bar
/// has shrunk, between Home and Search.
@available(iOS 26.0, *)
struct AccessoryMiniPlayer: View {
    let tab: AppTab
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        MiniPlayer(tab: tab, accessory: true, inline: placement == .inline)
    }
}

/// The mini player. Shown by the tab shell only while something is loaded.
struct MiniPlayer: View {
    let tab: AppTab
    /// Drawn on the tab bar's glass, so it brings no surface of its own.
    var accessory = false
    /// The shrunk bar's narrow slot: no skip button.
    var inline = false

    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    /// Read straight from the shared store so a host that builds the shell without the
    /// appearance environment (tests) still works; Observation tracks the read either way.
    private var appearance: AppearanceStore { .shared }
    @Environment(\.appearanceTheme) private var appearanceTheme
    @Environment(\.fontOptions) private var fonts
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var dragOffset: CGFloat = 0
    /// True for a moment after a swipe changed the song, so the new title doesn't blur in again over
    /// the one that already slid in.
    @State private var swapped = false
    @Environment(\.layoutDirection) private var layoutDirection
    /// How far a pull has raised the bar (a rubber band on the finger's travel).
    @State private var lift: CGFloat = 0
    @State private var axis: PlayerDockMotion.MiniAxis?
    @State private var slop: (y: CGFloat, began: Date)?
    /// True while the drag is alive. SwiftUI resets it even when the system cancels the drag and
    /// `onEnded` never runs.
    @GestureState private var dragging = false

    var body: some View {
        if let song = player.currentSong {
            content(song)
        }
    }

    private func content(_ song: Song) -> some View {
        // Mini-player style (Phase 5): the shape, surface and width change; the taps, swipes,
        // safe area and playback state are the same in every style.
        // A chosen terminal style keeps its own colours; otherwise a terminal Home layout lends its.
        let chosen = appearance.miniPlayerStyle
        let matched = accessory || chosen.terminalLook != nil ? nil : TerminalKit.bars
        let style = accessory ? MiniPlayerStyle.liquidGlass : matched?.look.miniStyle ?? chosen
        // The terminal styles: square, monospaced, on their own screen colour.
        let terminal = matched ?? style.terminalLook.map { TerminalKit.current($0) }
        let corner = terminal == nil ? AppTheme.artCorner : 0
        let shape = style == .edgeToEdge || terminal != nil ? AnyShape(Rectangle()) : AnyShape(Capsule(style: .continuous))
        let tinted = style == .artworkTinted
        let art: CGFloat = accessory ? 30 : 40
        let line = accessory ? nil : style.line
        @ViewBuilder
        func textBlock(_ shown: Song) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(style == .promptLine ? "> " + shown.title : shown.title)
                    .font(terminal?.font(.subheadline, .bold)
                          ?? fonts.titleFont(size: 16, typeSize: typeSize, fallback: Font.inter(16, .semibold, relativeTo: .body)))
                    .keepsTitleFace(fonts)
                    .lineLimit(1)
                    .accessibilityIdentifier("miniPlayer.title")
                    .songChangeBlur(shown.videoId, radius: swapped ? 0 : 8, rise: swapped ? 0 : 4)
                if shown.isExplicit == true {
                    Image(systemName: AppSymbol.explicit).font(.caption2).foregroundStyle(.secondary)
                }
            }
            if style != .capsule {
                Text(shown.artist)
                    .font(terminal?.font(.caption) ?? Font.inter(14, .medium, relativeTo: .subheadline))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("miniPlayer.artist")
            }
        }
        }

        return HStack(spacing: style == .capsule ? 8 : 10) {
            ArtworkImage(song: song, pixels: ArtworkSize.row, cornerRadius: corner)
                .frame(width: art, height: art)
                .opacity(router.nowPlaying.coversMiniArt && AppearanceStore.shared.playerStyle.line == nil ? 0 : 1)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { rect in
                    router.nowPlaying.reportMiniArt(MiniArt(rect: rect, corner: corner), on: tab)
                }
                .songChangeBlur(song.videoId, radius: 6, rise: 0)
            songSwipeText(current: song, textBlock: textBlock)

            // Dot Matrix's bar shows a level meter and one ringed play key; a swipe skips.
            if style == .discPill, !inline { DotBarLevels(color: appearanceTheme.accentColor) }

            playPauseButton
                .overlay {
                    if style == .discPill {
                        Circle().strokeBorder(Color.primary, lineWidth: 1.5)
                            .frame(width: 42, height: 42)
                            .allowsHitTesting(false)
                    }
                }
            if !inline, style != .discPill {
            Button {
                Haptics.shared.play(.skipNext)
                player.next()
            } label: {
                Image(systemName: AppSymbol.next)
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(player.controlsLocked)
            .opacity(player.controlsLocked ? 0.3 : 1)
            .accessibilityLabel(L10n.widgetNext)
            .accessibilityIdentifier("miniPlayer.next")
            }
        }
        .padding(.horizontal, style == .edgeToEdge ? AppTheme.gutter + 4 : 12)
        .padding(.vertical, accessory ? 2 : (style == .capsule ? 5 : 8))
        .fontDesign(terminal == nil ? nil : .monospaced)
        .foregroundStyle(terminal?.ink ?? (tinted ? Color.white : Color.primary),
                         terminal?.dim ?? (tinted ? Color.white.opacity(0.7) : Color.secondary))
        .overlay(alignment: .bottom) {
            if !accessory {
                MiniPlayerProgress(tint: terminal?.accent ?? appearanceTheme.accentColor)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 1)
            }
        }
        .background {
            // Artwork Tinted: one solid fill in the cover's darkest colour (white type on it).
            if tinted {
                ArtworkPaletteReader(artwork: song.thumbnailUrl, artPixels: ArtworkSize.row) { palette in
                    shape.fill(RGB(palette.background).scaled(0.5).color)
                }
                .accessibilityHidden(true)
            }
        }
        .background {
            if let terminal {
                ZStack {
                    if style == .titleBar { Rectangle().fill(.black).offset(x: 4, y: 4) }
                    Rectangle().fill(terminal.isLight ? terminal.paper : terminal.screen)
                    if style == .statusLine {
                        Rectangle().fill(terminal.faint).frame(height: 1).frame(maxHeight: .infinity, alignment: .top)
                    } else {
                        TerminalFrame(kit: terminal)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .modifier(MiniPlayerSurface(shape: shape, solid: settings.reduceDynamicBlur || style == .edgeToEdge || tinted,
                                    bare: accessory || terminal != nil || line != nil))
        .modifier(MiniLineSurface(line: line))
        .contentShape(shape)
        .onTapGesture {
            // Deliberately silent (Android): the sheet rising is its own confirmation.
            router.nowPlaying.open()
        }
        .gesture(drag)
        .onChange(of: dragging) { _, now in
            guard !now, let cancelled = axis else { return }
            cancelDrag(cancelled)
        }
        .offset(y: -lift)
        .padding(.horizontal, style == .edgeToEdge || accessory ? 0 : AppTheme.gutter)
        .frame(maxWidth: style == .capsule ? 340 : (style == .edgeToEdge ? .infinity : AppTheme.floatingBarMaxWidth))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("miniPlayer")
        .accessibilityAction(named: Text(L10n.nowPlaying)) { router.nowPlaying.open() }
        .accessibilityAction(named: Text(L10n.widgetNext)) { if !player.controlsLocked { player.next() } }
        .accessibilityAction(named: Text("Previous")) { if !player.controlsLocked { player.previous() } }
    }

    @ViewBuilder
    private var playPauseButton: some View {
        if player.isBuffering && player.playWhenReady {
            ProgressView()
                .frame(width: 40, height: 40)
                .accessibilityIdentifier("miniPlayer.loading")
        } else {
            Button {
                Haptics.shared.play(player.playWhenReady ? .pause : .resume)
                player.togglePlayPause()
            } label: {
                Image(systemName: player.playWhenReady ? AppSymbol.pause : AppSymbol.play)
                    .font(.system(size: 24, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.playWhenReady ? L10n.pause : L10n.play)
            .accessibilityIdentifier("miniPlayer.playPause")
        }
    }

    /// How far the old song has to travel before it has left, and the incoming one has arrived.
    private static let swipeSpan: CGFloat = 120

    /// The song text as a row that follows the finger: the playing song slides out and fades, the one
    /// it will change to slides in from the other side, and a release past the threshold glides it on.
    private func songSwipeText(current song: Song, textBlock: @escaping (Song) -> some View) -> some View {
        let forward = SongSwipe.isForward(dragOffset, rightToLeft: layoutDirection == .rightToLeft)
        let neighbour = dragOffset == 0 ? nil : player.neighbourSong(forward: forward)
        let progress = SongSwipe.progress(dragOffset, span: Self.swipeSpan)
        let direction: CGFloat = dragOffset < 0 ? -1 : 1
        let shift = min(abs(dragOffset), Self.swipeSpan) * direction
        return ZStack(alignment: .leading) {
            textBlock(song)
                .offset(x: shift * 0.75)
                .opacity(1 - progress)
                .blur(radius: progress * 3)
            if let neighbour {
                textBlock(neighbour)
                    .offset(x: shift * 0.75 - direction * Self.swipeSpan * 0.75)
                    .opacity(progress)
                    .blur(radius: (1 - progress) * 3)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
    }

    /// The finger is read in the window's space because the bar itself moves under it.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { value in
                let dock = router.nowPlaying
                if axis == nil {
                    axis = PlayerDockMotion.miniAxis(value.translation, pullAllowed: dock.allowsPull)
                    slop = (value.translation.height, value.time)
                }
                switch axis {
                case .swipe:
                    let raw = value.translation.width
                    let forward = SongSwipe.isForward(raw, rightToLeft: layoutDirection == .rightToLeft)
                    dragOffset = SongSwipe.travel(raw, hasNeighbour: player.neighbourSong(forward: forward) != nil)
                case .pull:
                    dock.hold(offset: PlayerDockMotion.pullOffset(
                        value.translation.height, from: value.startLocation.y, travel: dock.travel))
                    lift = PlayerDockMotion.pullLift((slop?.y ?? 0) - value.translation.height)
                case .scroll, nil:
                    break
                }
            }
            .onEnded { value in
                defer { axis = nil; slop = nil }
                switch axis {
                case .swipe:
                    endSwipe(value)
                case .pull:
                    endPull(value)
                case .scroll, nil:
                    break
                }
            }
    }

    /// A release past the threshold, or a flick, glides the old song out and the new one in, then
    /// changes the song with no jump (the incoming text is what the bar then shows at rest).
    private func endSwipe(_ value: DragGesture.Value) {
        let raw = value.translation.width
        let forward = SongSwipe.isForward(raw, rightToLeft: layoutDirection == .rightToLeft)
        let neighbour = player.neighbourSong(forward: forward)
        let commits = SongSwipe.commits(translation: raw, predictedEnd: value.predictedEndTranslation.width, threshold: 60)
        // A committed release counts as the full threshold for the action, whatever the finger's travel.
        let counted = commits ? (raw < 0 ? -1 : 1) * max(abs(raw), MiniPlayerSwipe.threshold) : raw
        let action = MiniPlayerSwipe.action(forTranslation: counted, verticalTranslation: value.translation.height,
                                            locked: player.controlsLocked)
        guard action == .next || action == .previous, neighbour != nil else {
            withAnimation(Motion.settle) { dragOffset = 0 }
            perform(action)
            return
        }
        swapped = true
        withAnimation(.easeOut(duration: 0.16)) {
            dragOffset = (raw < 0 ? -1 : 1) * Self.swipeSpan
        } completion: {
            perform(action)
            var instant = Transaction(animation: nil)
            instant.disablesAnimations = true
            withTransaction(instant) { dragOffset = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { swapped = false }
        }
    }

    /// The drag died without `onEnded`. A pull raised the cover and nobody released it.
    private func cancelDrag(_ cancelled: PlayerDockMotion.MiniAxis) {
        axis = nil
        slop = nil
        switch cancelled {
        case .pull:
            withAnimation(PlayerDockMotion.liftSpringBack) { lift = 0 }
            router.nowPlaying.abandonHold()
        case .swipe:
            withAnimation(Motion.settle) { dragOffset = 0 }
        case .scroll:
            break
        }
    }

    private func endPull(_ value: DragGesture.Value) {
        let dock = router.nowPlaying
        withAnimation(PlayerDockMotion.liftSpringBack) { lift = 0 }
        guard dock.isPresented else { return }
        let seconds = max(value.time.timeIntervalSince(slop?.began ?? value.time), 0.05)
        let release = PlayerDockMotion.pullRelease(
            offset: dock.travel * (1 - dock.fraction),
            travel: dock.travel,
            releaseVelocity: value.velocity.height,
            averageVelocity: (value.translation.height - (slop?.y ?? 0)) / seconds
        )
        if release.opens {
            dock.open(velocity: release.velocity)
        } else {
            dock.close(velocity: release.velocity)
        }
    }

    private func perform(_ action: MiniPlayerSwipe) {
        Self.perform(action, on: player)
    }

    /// Applies a swipe's outcome to the player (separate so tests can drive it).
    @MainActor
    static func perform(_ action: MiniPlayerSwipe, on player: PlayerController, haptics: Haptics? = nil) {
        let haptics = haptics ?? .shared
        switch action {
        case .next:
            haptics.play(.skipNext)
            player.next()
        case .previous:
            haptics.play(.skipPrevious)
            player.previous()
        case .blocked:
            player.notice = QueueNotice(message: L10n.listenTogetherHostOnlyNotice, symbol: nil)
        case .none:
            break
        }
    }
}

/// A design line's own bar.
private struct MiniLineSurface: ViewModifier {
    let line: DesignLine?
    @Environment(\.appearanceTheme) private var theme

    func body(content: Content) -> some View {
        if let line {
            content.lineSurface(line, radius: line == .dot ? 32 : nil,
                                // Solid: the page scrolls under this bar, and must not show through its words.
                                fill: theme.elevatedColor)
                .overlay {
                    if line == .dot { Capsule().strokeBorder(Color.primary.opacity(0.7), lineWidth: 1.2).allowsHitTesting(false) }
                }
        } else {
            content
        }
    }
}

/// Dot Matrix's still level meter, red through the middle.
private struct DotBarLevels: View {
    var color: Color

    var body: some View {
        Canvas { context, size in
            let heights: [CGFloat] = [3, 8, 6, 14, 22, 30, 24, 12, 16, 5]
            for (index, height) in heights.enumerated() {
                let bar = CGRect(x: CGFloat(index) * 5, y: (size.height - height) / 2, width: 2.2, height: height)
                context.fill(Path(roundedRect: bar, cornerRadius: 1.1),
                             with: .color((3...7).contains(index) ? color : .primary))
            }
        }
        .frame(width: 48, height: 30)
        .padding(.trailing, 4)
        .accessibilityHidden(true)
    }
}

/// The thin progress line along the bottom of the mini player. Its own view so the four-times-a-
/// second position only redraws this, not the bar (PlayerConnection.kt's `PlaybackPosition`).
private struct MiniPlayerProgress: View {
    @Environment(PlayerController.self) private var player
    var tint: Color = .primary

    var body: some View {
        let duration = player.duration
        let position = player.position
        let fraction = duration > 0 ? min(max(position / duration, 0), 1) : 0
        GeometryReader { proxy in
            Capsule()
                .fill(tint.opacity(0.85))
                .frame(width: proxy.size.width * fraction, height: 2)
        }
        .frame(height: 2)
        .accessibilityElement()
        .accessibilityIdentifier("miniPlayer.progress")
        .accessibilityLabel(L10n.nowPlaying)
        .accessibilityValue(String(format: "%.1f", position))
    }
}

/// The mini player's surface: nothing on the Liquid Glass bar, which brings its own; otherwise
/// the shared pill, or a solid fill under Reduce Dynamic Blur.
private struct MiniPlayerSurface<S: Shape>: ViewModifier {
    let shape: S
    let solid: Bool
    var bare = false

    func body(content: Content) -> some View {
        if bare {
            content
        } else if solid {
            content
                .background { shape.fill(Color(uiColor: .secondarySystemBackground)) }
                .clipShape(shape)
        } else {
            content.modifier(PillSurface(shape: shape))
        }
    }
}

extension TerminalLook {
    /// The mini player shape that goes with the look.
    var miniStyle: MiniPlayerStyle {
        switch self {
        case .matrix: .promptLine
        case .amber, .cyber, .dos: .segmentBar
        case .unix: .statusLine
        case .retro: .titleBar
        }
    }
}

extension MiniPlayerStyle {
    var terminalLook: TerminalLook? {
        switch self {
        case .promptLine: .matrix
        case .segmentBar: .amber
        case .statusLine: .unix
        case .titleBar: .retro
        default: nil
        }
    }
}
