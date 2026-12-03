import BitChordCore
import SwiftUI
import Theming

// The ten Now Playing layouts (PlayerStyle, Phase 4).
//
// The layouts recompose the one portrait player rather than replacing it: the artwork's size, shape
// and place in its slot, what fills the rest of the slot (large type, the studio panel), the
// backdrop, and how the controls are set (full, compact, on glass, under a rule). The player's
// gestures, its dock transitions, the lyrics and queue panes and every control stay as they are, so
// switching a layout never touches playback.
//
// Every backdrop here is still. Nothing is an official video or an analysis of the audio: the
// studio panel shows only what the player measured. The one thing that moves is Vinyl's record,
// which turns only while the song plays on a visible player, and not in Low Power Mode or with
// Reduce Motion (or the app's Motion setting) on.

extension PlayerStyle {
    /// The artwork's corner on the card, given its side.
    func sleeveCorner(side: CGFloat) -> CGFloat {
        switch self {
        case .vinyl: side / 2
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
        case .vinyl: 0.9
        case .glass: 0.86
        case .essentialOLED: 0.72
        case .typographyFirst: 0.46
        case .hiFiStudio: 0.56
        default: 1
        }
    }

    /// Where a cover drawn smaller than its slot sits: Typography First sets it top-left over its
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
    var forcesFullBleed: Bool { self == .cinematic || self == .fullBleed }

    /// Full Bleed sets the title large over the banner's foot, on one solid colour from the cover:
    /// Cinematic keeps the plain banner over the artwork's mesh.
    var titleOverArtwork: Bool { self == .fullBleed }

    /// Glass floats the transport on a Liquid Glass capsule.
    var deckOnGlass: Bool { self == .glass }

    /// The quieter layouts set the transport compact, giving the room to the artwork or the type.
    var deckCompact: Bool { self == .essentialOLED || self == .typographyFirst || self == .hiFiStudio }

    /// Hi-Fi Studio rules a fine line over the deck, like a rack panel.
    var deckHairline: Bool { self == .hiFiStudio }

    /// Glass lays a still wash of the artwork's colours over the mesh.
    var drawsPaletteWash: Bool { self == .glass }

    /// Essential OLED draws true black: the artwork mesh is not rendered at all.
    var skipsMesh: Bool { self == .essentialOLED }

    /// The layouts that stand on one blurred copy of the cover rather than the mesh.
    var standsOnBlur: Bool { self == .vinyl || self == .typographyFirst || self == .lyricsFirst || self == .queueFocus }

    /// The record turns while the song plays (Vinyl only).
    var spinsSleeve: Bool { self == .vinyl }

    /// Opens on the lyrics pane.
    var opensLyrics: Bool { self == .lyricsFirst }

    /// Opens on the queue pane.
    var opensQueue: Bool { self == .queueFocus }
}

// MARK: - Backdrop

/// What the style draws over the artwork mesh. Nothing for the mesh-first styles.
struct PlayerStyleBackdrop: View {
    let style: PlayerStyle
    let artwork: String?
    let main: Bool

    var body: some View {
        ZStack {
            switch style {
            case .essentialOLED:
                Color.black
            case .vinyl, .lyricsFirst, .queueFocus:
                Color.black.opacity(0.35)
            case .typographyFirst:
                Color.black.opacity(0.6)
            case .hiFiStudio:
                Color(white: 0.05).opacity(0.86)
            case .fullBleed:
                // The banner's foot meets one solid colour: the cover's darkest.
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    RGB(palette.background).scaled(0.45).color
                }
            case .glass:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    PaletteWash(palette: palette)
                }
                .overlay(Color.black.opacity(0.18))
            default:
                EmptyView()
            }
        }
        .opacity(main || style == .essentialOLED ? 1 : 0)
        .animation(.easeInOut(duration: 0.36), value: main)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Palette wash

/// A still aurora in the artwork's colours: the Glass backdrop.
struct PaletteWash: View {
    let palette: ArtworkPalette

    var body: some View {
        LivingAurora(colors: [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color.opacity(0.9),
                              RGB(palette.accent).scaled(0.6, lift: 0.2).color],
                     base: RGB(palette.background).scaled(0.5).color)
            .accessibilityHidden(true)
    }
}

// MARK: - Sleeve styling

/// What a style adds to the artwork itself: Vinyl's grooves and its turn. Applied inside the
/// sleeve's clip. Every other cover is drawn as it is.
struct SleeveStyling: ViewModifier {
    let style: PlayerStyle
    /// Playing on a player that is open and settled (not mid-transition).
    let isPlaying: Bool

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase

    /// The record turns only while playing, visible, and allowed to move.
    private var turns: Bool {
        isPlaying && motion != .off && scenePhase == .active && !PowerState.shared.lowPower
    }

    func body(content: Content) -> some View {
        if style.spinsSleeve {
            // The only clock on the player: a slow turn (about 8 rpm) at 30 fps. Paused, it
            // schedules no frames at all.
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !turns)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                content
                    .overlay { grooves }
                    .rotationEffect(.degrees(turns ? (t * 33.3 / 60 * 360 * 0.25).truncatingRemainder(dividingBy: 360) : 0))
            }
        } else {
            content
        }
    }

    private var grooves: some View {
        ZStack {
            RadialGradient(stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .black.opacity(0.0), location: 0.33),
                .init(color: .black.opacity(0.55), location: 0.36),
                .init(color: .black.opacity(0.35), location: 0.7),
                .init(color: .black.opacity(0.6), location: 1.0),
            ], center: .center, startRadius: 0, endRadius: 220)
            ForEach(0..<9, id: \.self) { i in
                Circle().strokeBorder(Color.white.opacity(0.05), lineWidth: 0.6).padding(CGFloat(i) * 9 + 4)
            }
            Circle().fill(Color.black).frame(width: 14, height: 14)
        }
        .allowsHitTesting(false)
    }
}
