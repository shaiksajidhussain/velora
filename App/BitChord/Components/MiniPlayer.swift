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

/// The mini player. Shown by the tab shell only while something is loaded.
struct MiniPlayer: View {
    let tab: AppTab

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
        let style = appearance.miniPlayerStyle
        let shape = style == .edgeToEdge ? AnyShape(Rectangle()) : AnyShape(Capsule(style: .continuous))
        let tinted = style == .artworkTinted
        return HStack(spacing: style == .capsule ? 8 : 10) {
            ArtworkImage(song: song, pixels: ArtworkSize.row)
                .frame(width: 40, height: 40)
                .opacity(router.nowPlaying.coversMiniArt ? 0 : 1)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { rect in
                    router.nowPlaying.reportMiniArt(MiniArt(rect: rect, corner: AppTheme.artCorner), on: tab)
                }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(song.title)
                        .font(fonts.titleFont(size: 16, typeSize: typeSize, fallback: AppTheme.Typeface.title))
                        .keepsTitleFace(fonts)
                        .lineLimit(1)
                        .accessibilityIdentifier("miniPlayer.title")
                    if song.isExplicit == true {
                        Image(systemName: AppSymbol.explicit).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if style != .capsule {
                    Text(song.artist)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .accessibilityIdentifier("miniPlayer.artist")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .offset(x: dragOffset * 0.35)

            playPauseButton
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
        .padding(.horizontal, style == .edgeToEdge ? AppTheme.gutter + 4 : 12)
        .padding(.vertical, style == .capsule ? 5 : 8)
        .foregroundStyle(tinted ? Color.white : Color.primary, tinted ? Color.white.opacity(0.7) : Color.secondary)
        .overlay(alignment: .bottom) {
            MiniPlayerProgress(tint: appearanceTheme.accentColor)
                .padding(.horizontal, 22)
                .padding(.bottom, 1)
        }
        .background {
            // Premium surface: Liquid Glass lit by the artwork (Adaptive backgrounds), or a solid
            // fill when Reduce Dynamic Blur or Reduced glass asks for one.
            // Artwork Tinted: one solid fill in the cover's darkest colour (white type on it).
            if tinted {
                ArtworkPaletteReader(artwork: song.thumbnailUrl, artPixels: ArtworkSize.row) { palette in
                    shape.fill(RGB(palette.background).scaled(0.5).color)
                }
                .accessibilityHidden(true)
            } else if appearance.adaptiveBackgrounds, style != .edgeToEdge {
                ArtworkPaletteReader(artwork: song.thumbnailUrl, artPixels: ArtworkSize.row) { palette in
                    shape.fill(RGB(palette.accent).color.opacity(0.12))
                }
                .accessibilityHidden(true)
            }
        }
        .modifier(MiniPlayerSurface(shape: shape, solid: settings.reduceDynamicBlur || style == .edgeToEdge || tinted))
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
        .padding(.horizontal, style == .edgeToEdge ? 0 : AppTheme.gutter)
        .frame(maxWidth: style == .capsule ? 340 : (style == .edgeToEdge ? .infinity : AppTheme.floatingBarMaxWidth))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("miniPlayer")
        .accessibilityAction(named: Text(L10n.nowPlaying)) { router.nowPlaying.open() }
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
                    dragOffset = value.translation.width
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
                    withAnimation(.spring(duration: 0.25)) { dragOffset = 0 }
                    perform(MiniPlayerSwipe.action(
                        forTranslation: value.translation.width,
                        verticalTranslation: value.translation.height,
                        locked: player.controlsLocked
                    ))
                case .pull:
                    endPull(value)
                case .scroll, nil:
                    break
                }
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
            withAnimation(.spring(duration: 0.25)) { dragOffset = 0 }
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

/// The mini player's surface: an interactive Liquid Glass capsule on iOS 26 (following the Glass
/// Intensity setting), the old material bar elsewhere, a solid fill under Reduce Dynamic Blur.
private struct MiniPlayerSurface<S: Shape>: ViewModifier {
    let shape: S
    let solid: Bool
    @Environment(\.glassIntensity) private var intensity
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if solid || intensity == .reduced {
            solidBar(content)
        } else {
            glassBar(content)
        }
    }

    private func solidBar(_ content: Content) -> some View {
        content
            .background { shape.fill(Color(uiColor: .secondarySystemBackground)) }
            .clipShape(shape)
    }

    private func glassBar(_ content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *), !reduceTransparency {
                // Clear glass, so what scrolls under the bar shows through, with a light rim on the
                // edge it catches (as on Android).
                content
                    // A light dimming under the type keeps it readable over a pale cover.
                    .background { shape.fill(Color.black.opacity(0.32)) }
                    .clipShape(shape)
                    .glassEffect(.clear.interactive(), in: shape)
                    .overlay {
                        shape.stroke(
                            LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06), .white.opacity(0.22)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 0.8)
                    }
                    .allowsHitTesting(true)
            } else {
                content
                    .clipShape(shape)
                    .glassSurface(in: shape, interactive: true)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
    }
}
