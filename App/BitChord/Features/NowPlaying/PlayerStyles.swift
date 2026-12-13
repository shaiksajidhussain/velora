import BitChordCore
import SwiftUI
import Theming

// The thirteen Now Playing layouts (PlayerStyle, Phase 4 and 5).
//
// The layouts recompose the one portrait player rather than replacing it: the artwork's size, shape
// and place in its slot, what fills the rest of the slot (large type, the studio panel, the record,
// the orbit, the sculpted well), the backdrop, and how the controls are set (full, compact, floating,
// on a glass panel, under a rule). The player's gestures, its dock transitions, the lyrics and queue
// panes and every control stay as they are, so switching a layout never touches playback.
//
// Every backdrop here is still. Nothing is an official video or an analysis of the audio: the
// studio panel shows only what the player measured. The one thing that moves is Vinyl Studio's
// record, which turns only while the song plays on a visible player, when its Turning option is on,
// and not in Low Power Mode or with Reduce Motion (or the app's Motion setting) on.

extension PlayerStyle {
    /// The artwork's corner on the card, given its side.
    func sleeveCorner(side: CGFloat) -> CGFloat {
        switch self {
        case .vinyl, .orbitGlass, .softTouch: side / 2
        case .essentialOLED, .typographyFirst: 2
        case .hiFiStudio: 4
        case .glass: 26
        case .lyricsFirst, .queueFocus: 14
        default: 8
        }
    }

    /// The artwork's scale in its slot.
    var sleeveScale: CGFloat {
        switch self {
        // Vinyl Studio: the cover is the record's label; the disc fills the slot around it.
        case .vinyl: 0.42
        case .glass: 0.86
        case .essentialOLED: 0.72
        case .typographyFirst: 0.46
        case .hiFiStudio: 0.56
        // Orbit Glass leaves room for its ring and the neighbours either side.
        case .orbitGlass: 0.62
        case .softTouch: 0.74
        default: 1
        }
    }

    /// Where a cover drawn smaller than its slot sits: Typography OLED sets it top-left over its
    /// type, Hi-Fi Studio sets it top-centre over its panel.
    var sleeveAnchor: UnitPoint {
        switch self {
        case .typographyFirst: .topLeading
        case .hiFiStudio: .top
        default: .center
        }
    }

    /// The shift that puts a cover drawn at `sleeveScale` on its anchor, for a slot of `side`.
    func sleeveShift(side: CGFloat) -> CGSize {
        let room = side * (1 - sleeveScale) / 2
        return CGSize(width: (sleeveAnchor.x - 0.5) * 2 * room, height: (sleeveAnchor.y - 0.5) * 2 * room)
    }

    /// The cover goes edge to edge (the full-bleed banner) on a phone. Cinematic follows the
    /// Full-bleed setting instead (see NowPlayingScreen).
    var forcesFullBleed: Bool { self == .cinematic || self == .fullBleed || self == .glass || self == .portraitCinema }

    /// Immersive Fullscreen floats the transport on a Liquid Glass capsule over its banner.
    var deckOnGlass: Bool { self == .fullBleed }

    /// Floating Glass Dock gathers the credits, progress, transport, lyrics and queue keys on one
    /// compact glass panel under the full-screen cover.
    var deckOnPanel: Bool { self == .glass }

    /// The quieter layouts set the transport compact, giving the room to the artwork or the type.
    var deckCompact: Bool {
        switch self {
        case .essentialOLED, .typographyFirst, .hiFiStudio, .orbitGlass, .portraitCinema, .glass: true
        default: false
        }
    }

    /// Hi-Fi Studio rules a fine line over the deck, like a rack panel.
    var deckHairline: Bool { self == .hiFiStudio }

    /// Soft Touch stands on a still pastel surface in the cover's colours.
    var drawsSoftSurface: Bool { self == .softTouch }

    /// Essential OLED and Typography OLED draw true black: the artwork mesh is not rendered at all.
    var skipsMesh: Bool { self == .essentialOLED || self == .typographyFirst || drawsOwnPage }

    /// The layouts that stand on one blurred copy of the cover rather than the mesh.
    var standsOnBlur: Bool {
        switch self {
        case .vinyl, .lyricsFirst, .queueFocus, .glass, .orbitGlass, .portraitCinema: true
        default: false
        }
    }

    /// The record turns while the song plays (Vinyl Studio only, and only with Turning on).
    var spinsSleeve: Bool { self == .vinyl }

    /// Opens on the lyrics pane.
    var opensLyrics: Bool { self == .lyricsFirst }

    /// Opens on the queue pane.
    var opensQueue: Bool { self == .queueFocus }

    /// The layouts built around one artwork shape, named for the explanation shown when another
    /// shape is chosen.
    var fixedArtwork: String? {
        switch self {
        case .vinyl: "a record with the cover as its label"
        case .orbitGlass: "a round cover inside its ring"
        case .softTouch: "a round, sculpted cover"
        case .glass, .fullBleed, .portraitCinema: "the cover filling the screen"
        default: nil
        }
    }

    /// Whether the artwork may go full bleed in this layout.
    var allowsFullBleed: Bool {
        switch self {
        case .essentialOLED, .typographyFirst, .hiFiStudio: false
        default: true
        }
    }

    /// The corner after the person's artwork presentation (when this layout allows it).
    func sleeveCorner(side: CGFloat, presentation: ArtworkPresentation) -> CGFloat {
        guard presentation.incompatibility(with: self) == nil else { return sleeveCorner(side: side) }
        switch presentation {
        case .square: return 2
        case .rounded: return min(side * 0.08, 28)
        case .circular: return side / 2
        case .framed: return 3
        case .automatic, .fullBleed: return sleeveCorner(side: side)
        }
    }

    /// Whether the banner is up, after the person's artwork presentation.
    func fullBleed(presentation: ArtworkPresentation, cinematicSetting: Bool) -> Bool {
        if presentation.incompatibility(with: self) == nil {
            switch presentation {
            case .fullBleed: return true
            case .square, .rounded, .circular, .framed: return false
            case .automatic: break
            }
        }
        return self == .cinematic ? cinematicSetting : forcesFullBleed
    }
}

// MARK: - Backdrop

/// What the style draws over the artwork mesh. Nothing for the mesh-first styles.
struct PlayerStyleBackdrop: View {
    let style: PlayerStyle
    let artwork: String?
    let main: Bool

    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        ZStack {
            switch style {
            case .dotTurntable, .brutalSlab:
                if let line = style.line { LinePlayerBackdrop(line: line, main: main) }
            case .processMonitor, .scope, .manPage, .mediaWindow:
                TerminalPlayerBackdrop(look: style.terminalLook ?? .matrix)
            case .essentialOLED, .typographyFirst:
                Color.black
            case .vinyl, .lyricsFirst, .queueFocus, .orbitGlass:
                Color.black.opacity(0.35)
            case .portraitCinema:
                Color.black.opacity(0.5)
            case .glass:
                Color.black.opacity(0.22)
            case .hiFiStudio:
                Color(white: 0.05).opacity(0.86)
            case .fullBleed:
                // The banner's foot meets one solid colour: the cover's darkest.
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    RGB(palette.background).scaled(0.45).color
                }
            case .softTouch:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    SoftTouchSurface.colour(palette: palette, lightTheme: !theme.isDark).color
                }
            default:
                EmptyView()
            }
        }
        .opacity(main || style.skipsMesh ? 1 : 0)
        .animation(.easeInOut(duration: 0.36), value: main)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Sleeve styling

/// What a style adds to the artwork itself: Vinyl Studio's label turns, with a spindle hole.
/// Applied inside the sleeve's clip. Every other cover is drawn as it is.
struct SleeveStyling: ViewModifier {
    let style: PlayerStyle
    /// Playing on a player that is open and settled (not mid-transition).
    let isPlaying: Bool

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase

    /// The record turns only while playing, visible, allowed to move, and asked to.
    private var turns: Bool {
        isPlaying && motion != .off && scenePhase == .active && !PowerState.shared.reduced && AppearanceStore.shared.vinylTurns
    }

    func body(content: Content) -> some View {
        if style.spinsSleeve {
            // The only clock on the player: a slow turn (about 8 rpm) at 30 fps. Paused, it
            // schedules no frames at all.
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !turns)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                content
                    .overlay { label }
                    .rotationEffect(.degrees(turns ? (t * 33.3 / 60 * 360 * 0.25).truncatingRemainder(dividingBy: 360) : 0))
            }
        } else {
            content
        }
    }

    /// The label's sheen ring and the spindle hole.
    private var label: some View {
        ZStack {
            Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 2)
            Circle().fill(Color.black).frame(width: 12, height: 12)
            Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5).frame(width: 12, height: 12)
        }
        .allowsHitTesting(false)
    }
}

/// Soft Touch's surface: a pastel from the cover, dusk-light under a light theme and deep under a
/// dark one. Both keep the player's white type at 4.5:1 or better.
enum SoftTouchSurface {
    static func colour(palette: ArtworkPalette, lightTheme: Bool) -> RGB {
        let base = RGB(palette.background)
        return lightTheme ? base.scaled(0.42, lift: 0.1) : base.scaled(0.3, lift: 0.05)
    }
}
