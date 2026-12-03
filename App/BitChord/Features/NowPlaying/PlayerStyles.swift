import BitChordCore
import SwiftUI
import Theming

// The Now Playing layouts (PlayerStyle).
//
// The layouts restyle the one portrait player rather than replacing it: the artwork's shape and
// size, the backdrop, the deck's surface and whether the cover goes full bleed. The player's
// gestures, its dock transitions, the lyrics and queue panes and every control stay as they are,
// so switching a layout never touches playback.
//
// Every backdrop here is a still wash of the artwork's colours (Phase 4 retired the moving visual
// presets). None of it is an official video or an analysis of the audio. The one thing that moves
// is Vinyl's record, which turns while the song plays.

extension PlayerStyle {
    /// The artwork's corner on the card, given its side.
    func sleeveCorner(side: CGFloat) -> CGFloat {
        switch self {
        case .vinyl, .auroraGlass, .nebulaGlass: side / 2
        case .minimal, .editorial, .mosaicFlow: 2
        case .glass, .spatialGlass: 26
        case .aurora: 22
        case .pureLiquid: 30
        case .auroraFlow: 28
        case .liquidEmerald: 20
        case .liquidChrome: 16
        default: 8
        }
    }

    /// The artwork's scale on the card (Aurora makes the cover a small jewel).
    var sleeveScale: CGFloat {
        switch self {
        case .aurora: 0.6
        case .minimal: 0.84
        case .auroraGlass, .vinyl: 0.9
        case .lyricsFocus: 0.72
        case .waveform: 0.82
        case .nebulaGlass: 0.78
        case .pureLiquid, .auroraFlow, .spatialGlass: 0.86
        case .liquidChrome, .liquidEmerald: 0.9
        default: 1
        }
    }

    /// The cover goes edge to edge (the full-bleed banner) on a phone.
    var forcesFullBleed: Bool { self == .cinematic || self == .immersive || self == .mosaicFlow || self == .livingCinema }

    /// The glass layouts float the transport on a Liquid Glass capsule (only the transport: the
    /// whole deck in one big panel crowded the screen).
    var deckOnGlass: Bool {
        switch self {
        case .glass, .mosaicFlow, .auroraGlass, .pureLiquid, .livingCinema, .nebulaGlass, .spatialGlass: true
        default: false
        }
    }

    /// Liquid Chrome rules a fine polished line over the deck instead.
    var deckHairline: Bool { self == .liquidChrome }

    /// Where the cover sits in its square slot when it is drawn smaller than the slot: the
    /// layout's composition. Liquid Emerald hangs it high over its water, Spatial Glass rests it
    /// on the title, Liquid Chrome sets it off-centre like a print.
    var sleeveAnchor: UnitPoint {
        switch self {
        case .liquidEmerald: .top
        case .spatialGlass: .bottom
        case .liquidChrome: .bottomLeading
        default: .center
        }
    }

    /// The shift that puts a cover drawn at `sleeveScale` on its anchor, for a slot of `side`.
    func sleeveShift(side: CGFloat) -> CGSize {
        let room = side * (1 - sleeveScale) / 2
        return CGSize(width: (sleeveAnchor.x - 0.5) * 2 * room, height: (sleeveAnchor.y - 0.5) * 2 * room)
    }

    /// The layout lays a still wash of the artwork's colours over the mesh.
    var drawsPaletteWash: Bool {
        switch self {
        case .aurora, .auroraGlass, .waveform, .pureLiquid, .auroraFlow, .liquidChrome, .nebulaGlass, .liquidEmerald, .spatialGlass: true
        default: false
        }
    }

    /// Living Cinema draws the current synced line large over the artwork.
    var showsCinemaLyrics: Bool { self == .livingCinema }

    /// The record turns while the song plays (Vinyl only).
    var spinsSleeve: Bool { self == .vinyl }

    /// Opens on the lyrics pane.
    var opensLyrics: Bool { self == .lyricsFocus }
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
            case .minimal:
                Color.black
            case .vinyl, .editorial:
                Color.black.opacity(style == .editorial ? 0.55 : 0.35)
            case .lyricsFocus:
                Color.black.opacity(0.35)
            case _ where style.drawsPaletteWash:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    PaletteWash(palette: palette)
                        .animation(.easeInOut(duration: 0.6), value: palette)
                }
                .overlay(Color.black.opacity(0.18))
            default:
                EmptyView()
            }
        }
        .opacity(main ? 1 : 0)
        .animation(.easeInOut(duration: 0.36), value: main)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Palette wash

/// A still aurora in the artwork's colours: the backdrop of the glass and experience layouts.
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

/// What a style adds to the artwork itself: Vinyl's grooves and its turn while the song plays, and
/// the experience layouts' surface (SleeveSurface). Applied inside the sleeve's clip. Every other
/// cover is still: Phase 3's Living Cover drift is retired.
struct SleeveStyling: ViewModifier {
    let style: PlayerStyle
    let isPlaying: Bool

    @Environment(\.effectiveMotion) private var motion

    func body(content: Content) -> some View {
        if style.spinsSleeve {
            // The only clock left on the player: a slow turn (about 8 rpm) at 30 fps while playing.
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !(isPlaying && motion != .off))) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                content
                    .overlay { grooves }
                    .rotationEffect(.degrees(motion != .off ? (t * 33.3 / 60 * 360 * 0.25).truncatingRemainder(dividingBy: 360) : 0))
            }
        } else {
            content.modifier(SleeveSurface(style: style))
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
