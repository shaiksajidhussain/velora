import BitChordCore
import SwiftUI
import Theming

// The background engine (Phase 4.1): still backgrounds behind every tab.
//
// Nothing here moves or redraws on a clock. Each background is drawn once for its size and colours
// (flattened into one bitmap where it has blur), so an idle screen costs nothing to keep up. Artwork
// Adaptive follows the playing cover with a brief cross-fade when the song changes.

/// The background behind every tab. Theme Default is the theme's own canvas, and the default.
enum AppBackground: String, CaseIterable, Identifiable, Sendable {
    case themeCanvas, pureBlack, crimsonGlow, violetGlow, oceanGlow, emeraldGlow, amberGlow, artworkGlow, silk, liquidMetal, liquid, softBlush, softLavender, softMint, softSky, artworkAdaptive, artworkSilk, artworkLiquid
    case violetHaze, twilightBlur, liquidViolet, liquidOcean, liquidSunset
    case midnight, deepPurple, sunset, forest
    case starfield, waves, grain
    case bokeh, contour, retroGrid, vinylRings, constellation, sakura, honeycomb, rain,
         dotField, gridPaper,
         myPhoto

    var id: String { rawValue }

    /// Reads a stored value, moving the retired backgrounds (Phase 3's moving ones) to their still
    /// counterpart or to Theme Default.
    init(stored raw: String?) {
        switch raw {
        case nil: self = .themeCanvas
        case "silkMotion": self = .silk
        case "artworkFusion": self = .artworkAdaptive
        case let raw?: self = AppBackground(rawValue: raw) ?? .themeCanvas
        }
    }

    var title: String {
        switch self {
        case .dotField, .gridPaper: ["Dot Field", "Grid Paper"][(Self.allCases.firstIndex(of: self) ?? 0) - (Self.allCases.firstIndex(of: .dotField) ?? 0)]
        case .themeCanvas: "Theme Default"
        case .pureBlack: "Pure OLED Black"
        case .crimsonGlow: "Crimson Glow"
        case .violetGlow: "Violet Glow"
        case .oceanGlow: "Ocean Glow"
        case .emeraldGlow: "Emerald Glow"
        case .amberGlow: "Amber Glow"
        case .artworkGlow: "Artwork Glow"
        case .silk: "Silk"
        case .liquidMetal: "Liquid Metal"
        case .liquid: "Liquid"
        case .softBlush: "Soft Blush"
        case .softLavender: "Soft Lavender"
        case .softMint: "Soft Mint"
        case .softSky: "Soft Sky"
        case .artworkAdaptive: "Artwork Adaptive"
        case .artworkSilk: "Artwork Silk"
        case .artworkLiquid: "Artwork Liquid"
        case .violetHaze: "Violet Haze"
        case .twilightBlur: "Twilight Blur"
        case .liquidViolet: "Liquid Violet"
        case .liquidOcean: "Liquid Ocean"
        case .liquidSunset: "Liquid Sunset"
        case .midnight: "Midnight"
        case .deepPurple: "Deep Purple"
        case .sunset: "Sunset"
        case .forest: "Forest"
        case .starfield: "Stars"
        case .waves: "Waves"
        case .grain: "Grain"
        case .bokeh: "Bokeh"
        case .contour: "Contour Lines"
        case .retroGrid: "Retro Grid"
        case .vinylRings: "Vinyl Rings"
        case .constellation: "Constellation"
        case .sakura: "Sakura"
        case .honeycomb: "Honeycomb"
        case .rain: "Rain"
        case .myPhoto: "My Photo"
        }
    }

    var summary: String {
        switch self {
        case .dotField, .gridPaper: "The still " + (line?.title ?? "") + " backdrop, over your theme."
        case .themeCanvas: "Your theme's own canvas."
        case .pureBlack: "True black everywhere. Lightest on OLED and battery."
        case .crimsonGlow: "Red light from the top and bottom right, on black."
        case .violetGlow: "Violet light from the top and bottom right, on black."
        case .oceanGlow: "Blue light from the top and bottom right, on black."
        case .emeraldGlow: "Green light from the top and bottom right, on black."
        case .amberGlow: "Warm gold light from the top and bottom right, on black."
        case .artworkGlow: "The same two lights in the playing cover's colour."
        case .silk: "Soft satin folds in your accent, held still."
        case .liquidMetal: "A brushed, polished steel surface."
        case .liquid: "Glossy pools of your accent, flowing into each other."
        case .softBlush: "A soft gradient of peach and rose."
        case .softLavender: "A soft gradient of lilac and periwinkle."
        case .softMint: "A soft gradient of mint and pale aqua."
        case .softSky: "A soft gradient of pale blue and dawn pink."
        case .artworkAdaptive: "A still wash of the playing cover's colours, changing with the song."
        case .artworkSilk: "Satin folds in the playing cover's colours, changing with the song."
        case .artworkLiquid: "Glossy pools of the playing cover's colours, changing with the song."
        case .violetHaze: "Frosted violet, blue and rose, softly blurred."
        case .twilightBlur: "A blur of periwinkle and plum, like evening light."
        case .liquidViolet: "Wet violet glass, pooling on deep purple."
        case .liquidOcean: "Wet blue and teal glass on deep water."
        case .liquidSunset: "Molten orange and pink glass."
        case .midnight: "Deep navy falling to black."
        case .deepPurple: "Rich purple with a violet glow."
        case .sunset: "Plum into ember, the last of the light."
        case .forest: "Dark green with a soft glow."
        case .starfield: "A still night sky."
        case .waves: "Layered waves of blue and violet."
        case .grain: "A dusky gradient with a film grain."
        case .bokeh: "Soft circles of out-of-focus light."
        case .contour: "Fine map lines drifting across teal dark."
        case .retroGrid: "An eighties sunset over a neon grid."
        case .vinylRings: "The grooves of a record, catching the light."
        case .constellation: "Stars joined by faint lines."
        case .sakura: "Cherry petals falling through plum dusk."
        case .honeycomb: "A quiet lattice of amber hexagons."
        case .rain: "Streaks of rain on a blue night."
        case .myPhoto: "A picture from your library, as sharp or frosted as you like."
        }
    }

    var symbol: String {
        switch self {
        case .dotField, .gridPaper: line?.symbol ?? "square"
        case .themeCanvas: "square.fill"
        case .pureBlack: "circle.fill"
        case .crimsonGlow, .violetGlow, .oceanGlow, .emeraldGlow, .amberGlow, .artworkGlow: "light.max"
        case .silk: "wind"
        case .liquidMetal: "circle.hexagongrid"
        case .liquid: "drop.fill"
        case .softBlush, .softLavender, .softMint, .softSky: "circle.lefthalf.filled"
        case .artworkAdaptive: "photo.artframe"
        case .artworkSilk: "wind"
        case .artworkLiquid: "drop.fill"
        case .violetHaze, .twilightBlur: "aqi.medium"
        case .liquidViolet, .liquidOcean, .liquidSunset: "drop.fill"
        case .midnight, .deepPurple, .sunset, .forest: "circle.lefthalf.filled"
        case .starfield: "sparkles"
        case .waves: "water.waves"
        case .grain: "circle.dotted"
        case .bokeh: "circle.hexagonpath"
        case .contour: "map"
        case .retroGrid: "sun.horizon"
        case .vinylRings: "opticaldisc"
        case .constellation: "point.3.connected.trianglepath.dotted"
        case .sakura: "camera.macro"
        case .honeycomb: "hexagon"
        case .rain: "cloud.rain"
        case .myPhoto: "photo"
        }
    }

    /// Whether it takes its colours from the playing cover.
    var followsArtwork: Bool { self == .artworkAdaptive || self == .artworkSilk || self == .artworkLiquid || self == .artworkGlow }

    /// The colour of a glow background's light; nil for the rest, and for Artwork Glow, which
    /// takes the cover's.
    var glowHex: UInt32? {
        switch self {
        case .crimsonGlow: 0xB02E32
        case .violetGlow: 0x6D3BD1
        case .oceanGlow: 0x1F6FC4
        case .emeraldGlow: 0x138A5E
        case .amberGlow: 0xB87414
        default: nil
        }
    }

    var isGlow: Bool { glowHex != nil || self == .artworkGlow }

    /// The soft gradients' three light pastels.
    var softHex: [UInt32] {
        switch self {
        case .softBlush: [0xFFD6C9, 0xFBC4D4, 0xFFE9D6]
        case .softLavender: [0xDCD3FF, 0xC9D4FF, 0xF1DDFF]
        case .softMint: [0xC8F2E0, 0xBFE9F0, 0xE6F9D8]
        default: [0xC9E4FF, 0xFAD4E4, 0xE1E8FF]
        }
    }

    /// The colours "Customise on your own" lets the person change, in the order the editor lists
    /// them. Empty when the background has no colours of its own (Theme Default, Pure Black, the
    /// ones that follow the cover, My Photo and the two line patterns). `accent` stands in for the
    /// theme's colour, which Silk and the liquid backgrounds are built from.
    func editableColors(accent: UInt32) -> [UInt32] {
        if let glow = glowHex { return [glow] }
        if isDarkArt { return artColors }
        switch self {
        case .softBlush, .softLavender, .softMint, .softSky: return softHex
        case .silk: return [accent, 0xE9D5FF, 0xFBCFE8]
        case .liquidMetal, .liquid: return [accent]
        default: return []
        }
    }

    /// Whether there is anything to customise.
    var isCustomisable: Bool { !editableColors(accent: 0).isEmpty }

    /// What the editor calls each of ``editableColors(accent:)``.
    var colorLabels: [String] {
        if glowHex != nil { return ["Light"] }
        if isDarkArt { return ["Base"] + (1..<max(artColors.count, 1)).map { "Colour \($0)" } }
        switch self {
        case .softBlush, .softLavender, .softMint, .softSky, .silk: return ["Colour 1", "Colour 2", "Colour 3"]
        case .liquidMetal, .liquid: return ["Tint"]
        default: return []
        }
    }

    /// Whether the background replaces the pages' own canvas (the pages turn clear over it).
    var isGlobal: Bool { self != .themeCanvas }

    /// Drawn for a dark window only: these pin the app dark, or its text would be black on black.
    var forcesDark: Bool { self == .pureBlack || self == .myPhoto || isDarkArt || isGlow }
}

/// The background controls, persisted (AppearanceStore).
struct BackgroundTuning: Equatable, Sendable {
    /// 0.5…1.5: how bright the colour layers are.
    var brightness: Double = 1
    /// 0…1: how strong the colour is over the canvas.
    var intensity: Double = 0.7

    static let brightnessRange: ClosedRange<Double> = 0.5...1.5
    static let intensityRange: ClosedRange<Double> = 0...1
}

/// The background behind every tab, drawn behind each tab's navigation stack.
struct GlobalBackdrop: View {
    let background: AppBackground
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PlayerController.self) private var player

    var body: some View {
        BackgroundCanvas(background: background, tuning: AppearanceStore.shared.backgroundTuning, accent: theme.accentColor,
                         canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                         dark: colorScheme == .dark, artwork: player.currentSong?.thumbnailUrl)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// One background, at any size: the tab backdrop, the gallery tiles and Visual Studio's preview.
struct BackgroundCanvas: View {
    let background: AppBackground
    var tuning = BackgroundTuning()
    let accent: Color
    let canvas: Color
    let dark: Bool
    var artwork: String?

    /// The person's own colours for this background, when they have set them (Customise on your own).
    private var custom: [UInt32]? {
        let stored = AppearanceStore.shared.customBackgroundColors[background.rawValue]
        return stored?.count == background.editableColors(accent: 0).count ? stored : nil
    }

    /// The Brightness setting as a glow takes it.
    private var glowLift: Double { (tuning.brightness - 1) * 0.22 }

    var body: some View {
        ZStack {
            if background.isDarkArt {
                RGB(hex: (custom ?? background.artColors)[0]).color
            } else {
                background == .pureBlack || background == .myPhoto || background.isGlow ? Color.black : canvas
            }
            switch background {
            case .themeCanvas, .pureBlack:
                EmptyView()
            case .crimsonGlow, .violetGlow, .oceanGlow, .emeraldGlow, .amberGlow:
                CornerGlow(color: RGB(hex: custom?.first ?? background.glowHex ?? 0).color)
                    .brightness(glowLift)
                    .opacity(0.25 + 0.75 * tuning.intensity)
            case .artworkGlow:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    CornerGlow(color: RGB(palette.accent).color)
                        .animation(.easeInOut(duration: 0.6), value: palette)
                }
                .brightness(glowLift)
                .opacity(0.25 + 0.75 * tuning.intensity)
            case .silk:
                SilkStill(colors: custom.map { $0.map { RGB(hex: $0).color } } ?? [accent, RGB(hex: 0xE9D5FF).color, RGB(hex: 0xFBCFE8).color], dark: dark)
                    .opacity(layerOpacity)
            case .liquidMetal:
                MetalStill(tint: custom?.first.map { RGB(hex: $0).color } ?? accent, dark: dark)
                    .opacity(layerOpacity)
            case .liquid:
                LiquidStill(tint: custom?.first.map { RGB(hex: $0).color } ?? accent, dark: dark)
                    .opacity(layerOpacity)
            case .softBlush, .softLavender, .softMint, .softSky:
                SoftGradient(colors: softColors, dark: dark)
                    .opacity(layerOpacity)
            case .artworkAdaptive:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    AdaptiveWash(colors: [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color],
                                 base: dark ? RGB(palette.background).scaled(0.45).color : canvas)
                        // A brief cross-fade when the song (and so the palette) changes.
                        .animation(.easeInOut(duration: 0.6), value: palette)
                }
                .opacity(layerOpacity)
            case .artworkSilk, .artworkLiquid:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    ZStack {
                        if dark { RGB(palette.background).scaled(0.45).color }
                        if background == .artworkSilk {
                            SilkStill(colors: [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color], dark: dark)
                        } else {
                            LiquidStill(tint: RGB(palette.accent).color, dark: dark)
                        }
                    }
                    // A brief cross-fade when the song (and so the palette) changes.
                    .animation(.easeInOut(duration: 0.6), value: palette)
                }
                .opacity(layerOpacity)
            case .violetHaze, .twilightBlur, .liquidViolet, .liquidOcean, .liquidSunset,
                 .midnight, .deepPurple, .sunset, .forest, .starfield, .waves, .grain,
                 .bokeh, .contour, .retroGrid, .vinylRings, .constellation, .sakura, .honeycomb, .rain:
                // Over its own base, so these are always at their dark strength.
                DarkArtBackdrop(background: background, colors: custom)
                    .opacity(0.25 + 0.75 * tuning.intensity)
            case .dotField, .gridPaper:
                if let line = background.line {
                    LineBackdrop(line: line, accent: accent, dark: dark)
                        .opacity(0.4 + 0.6 * tuning.intensity)
                }
            case .myPhoto:
                PhotoBackdrop()
                    .opacity(0.25 + 0.75 * tuning.intensity)
            }
        }
        // A glow lifts its light only, so the black around it stays black.
        .brightness(background == .themeCanvas || background == .pureBlack || background.isGlow ? 0 : (tuning.brightness - 1) * (dark ? 0.22 : 0.12))
        .clipped()
        .accessibilityHidden(true)
    }

    /// The soft gradients' three colours (light pastels; dimmed over a dark canvas by SoftGradient).
    private var softColors: [Color] {
        let hex = custom ?? background.softHex
        // Over a dark canvas the same pastels, deepened, so light text stays legible.
        return hex.map { dark ? RGB(hex: $0).scaled(0.3).color : RGB(hex: $0).color }
    }

    /// Intensity over the canvas; light windows take the colour more gently so dark text stays legible.
    private var layerOpacity: Double {
        // Liquid runs the slider's whole range, from a faint tint to full strength.
        let i = background == .liquid || background == .artworkLiquid ? 0.06 + 0.94 * tuning.intensity : 0.25 + 0.75 * tuning.intensity
        return dark ? i : i * 0.55
    }
}

// MARK: - The still layers

/// A light in the top right corner, fading to black before halfway down. One plain gradient.
private struct CornerGlow: View {
    let color: Color

    var body: some View {
        // Sound Index's light: one off the upper right and one off the bottom, so the colour
        // reaches the whole screen.
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack {
                RadialGradient(colors: [color.opacity(0.9), .clear], center: UnitPoint(x: 1.05, y: 0.12),
                               startRadius: 0, endRadius: w * 0.95)
                RadialGradient(colors: [color.opacity(0.68), .clear], center: UnitPoint(x: 0.8, y: 1.05),
                               startRadius: 0, endRadius: w * 0.9)
            }
        }
    }
}

/// Silk: fine threads folded into satin, drawn once and flattened (the blur is baked in).
private struct SilkStill: View {
    let colors: [Color]
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            let threads = 46
            for i in 0..<threads {
                let f = Double(i) / Double(threads)
                var path = Path()
                let y0 = size.height * (0.15 + f * 0.7)
                path.move(to: CGPoint(x: -10, y: y0))
                for x in stride(from: -10.0, through: size.width + 10, by: 7) {
                    let fold = sin(x / 120 + 3.6 + f * 3.2) * 60 + sin(x / 53 - 5.4 + f * 6) * 14
                    path.addLine(to: CGPoint(x: x, y: y0 + fold * (0.6 + f)))
                }
                let sheen = 0.5 + 0.5 * sin(f * 9 - 10)
                ctx.stroke(path, with: .color(colors[i % colors.count].opacity((dark ? 0.08 : 0.12) + 0.22 * sheen)), lineWidth: 1.6)
            }
        }
        .blur(radius: 1.2)
        .drawingGroup()
    }
}

/// Liquid Metal: brushed steel bands with a pool of the accent, drawn once and flattened.
private struct MetalStill: View {
    let tint: Color
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            let steel: [Color] = dark
                ? [Color(white: 0.06), Color(white: 0.55), Color(white: 0.12), Color(white: 0.85), Color(white: 0.08)]
                : [Color(white: 0.72), Color(white: 0.98), Color(white: 0.6), Color(white: 1), Color(white: 0.7)]
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: steel),
                startPoint: CGPoint(x: 0, y: size.height * 0.25), endPoint: CGPoint(x: size.width, y: size.height * 0.8)))
            for band in 0..<7 {
                var path = Path()
                let base = size.height * (Double(band) + 0.5) / 7
                let phase = Double(band) * 1.7 + 4
                path.move(to: CGPoint(x: -20, y: base))
                for x in stride(from: -20.0, through: size.width + 20, by: 8) {
                    path.addLine(to: CGPoint(x: x, y: base + sin(x / 90 + phase) * 34 + sin(x / 37 - phase * 1.3) * 9))
                }
                let light = dark ? Color.white.opacity(0.22) : Color.white.opacity(0.6)
                let shade = dark ? Color.black.opacity(0.5) : Color.black.opacity(0.12)
                ctx.stroke(path, with: .color(band.isMultiple(of: 2) ? light : shade), style: StrokeStyle(lineWidth: 26, lineCap: .round))
            }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [tint.opacity(0.28), .clear]),
                center: CGPoint(x: size.width * 0.7, y: size.height * 0.3), startRadius: 0, endRadius: size.width))
        }
        .blur(radius: 14)
        .drawingGroup()
    }
}

/// Liquid: overlapping glossy pools of the accent and two neighbouring hues, with a highlight
/// on each, drawn once and flattened (the blur is baked in).
private struct LiquidStill: View {
    let tint: Color
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let hues = [tint, tint.hueShifted(0.05), tint.hueShifted(-0.06)]
            // Centre (fractions of the size), radius (fraction of the width), hue.
            let pools: [(CGFloat, CGFloat, CGFloat, Int)] = [
                (0.2, 0.18, 0.62, 0), (0.85, 0.32, 0.55, 1), (0.35, 0.62, 0.7, 2),
                (0.9, 0.82, 0.6, 0), (0.1, 0.95, 0.5, 1),
            ]
            for (x, y, r, hue) in pools {
                let c = CGPoint(x: w * x, y: h * y), radius = w * r
                let rect = CGRect(x: c.x - radius, y: c.y - radius * 0.8, width: radius * 2, height: radius * 1.6)
                ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
                    Gradient(colors: [hues[hue].opacity(dark ? 0.85 : 0.6), hues[hue].opacity(0)]),
                    center: c, startRadius: 0, endRadius: radius))
                // The gloss: a small bright spot up and to the left of each pool's centre.
                let gloss = CGPoint(x: c.x - radius * 0.3, y: c.y - radius * 0.3)
                ctx.fill(Path(ellipseIn: CGRect(x: gloss.x - radius * 0.22, y: gloss.y - radius * 0.14, width: radius * 0.44, height: radius * 0.28)),
                         with: .radialGradient(Gradient(colors: [.white.opacity(dark ? 0.22 : 0.45), .clear]),
                                               center: gloss, startRadius: 0, endRadius: radius * 0.22))
            }
        }
        .blur(radius: 52 - 48 * AppearanceStore.shared.liquidity)
        .drawingGroup()
    }
}

/// The soft gradients: a gentle diagonal of three pastels. Plain gradients.
private struct SoftGradient: View {
    let colors: [Color]
    let dark: Bool

    var body: some View {
        let c = colors
        ZStack {
            LinearGradient(colors: c, startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [c[2].opacity(0.9), .clear], center: UnitPoint(x: 0.8, y: 0.2), startRadius: 0, endRadius: 360)
        }
    }
}

/// Artwork Adaptive: three soft pools of the cover's colours over a deep base. Plain gradients.
struct AdaptiveWash: View {
    let colors: [Color]
    let base: Color

    var body: some View {
        let c = colors.isEmpty ? [Color.gray] : colors
        ZStack {
            base
            RadialGradient(colors: [c[0].opacity(0.55), .clear], center: UnitPoint(x: 0.15, y: 0.1), startRadius: 0, endRadius: 420)
            RadialGradient(colors: [c[1 % c.count].opacity(0.45), .clear], center: UnitPoint(x: 0.9, y: 0.45), startRadius: 0, endRadius: 380)
            RadialGradient(colors: [c[2 % c.count].opacity(0.4), .clear], center: UnitPoint(x: 0.35, y: 0.95), startRadius: 0, endRadius: 360)
        }
    }
}

// MARK: - Glass surfaces

/// A still glass reflection: a soft diagonal band of light and a brighter rim, clipped to `shape`.
/// (Phase 3's moving sweep and turning rim were retired in Phase 4: decoration that ran for as long
/// as a card was on screen.)
struct LiquidSheen<S: Shape>: ViewModifier {
    let shape: S
    var strength: Double = 1

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        // The Liquidity setting scales the gloss: half is the original look.
        let strength = strength * (0.2 + 1.6 * AppearanceStore.shared.liquidity)
        return content.overlay {
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                let light = colorScheme == .dark ? 0.32 : 0.55
                ZStack {
                    LinearGradient(colors: [.clear, .white.opacity(light * strength), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: w * 0.45, height: (w * w + h * h).squareRoot() * 1.2)
                        .rotationEffect(.degrees(22))
                        .offset(x: -w * 0.2)
                    shape.stroke(LinearGradient(colors: [.white.opacity(0.7 * strength), .white.opacity(0.1 * strength), .white.opacity(0.35 * strength)],
                                                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
                }
                .frame(width: w, height: h)
            }
            .clipShape(shape)
            .blendMode(.plusLighter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// A polished chrome rim: a still steel gradient stroke round the shape.
struct ChromeRim<S: Shape>: ViewModifier {
    let shape: S
    var width: CGFloat = 2

    func body(content: Content) -> some View {
        content.overlay {
            shape.stroke(AngularGradient(colors: [Color(white: 0.95), Color(white: 0.35), Color(white: 0.8), Color(white: 0.2),
                                                  Color(white: 1), Color(white: 0.4), Color(white: 0.95)], center: .center), lineWidth: width)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

extension View {
    /// A still glass reflection over the view, clipped to `shape`.
    func liquidSheen(in shape: some Shape, strength: Double = 1) -> some View {
        modifier(LiquidSheen(shape: shape, strength: strength))
    }

    /// A polished chrome rim round `shape`.
    func chromeRim(in shape: some Shape, width: CGFloat = 2) -> some View {
        modifier(ChromeRim(shape: shape, width: width))
    }
}

private extension Color {
    /// The same colour with its hue turned by `amount` (a fraction of the colour wheel).
    func hueShifted(_ amount: Double) -> Color {
        var h: CGFloat = 0, sat: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getHue(&h, saturation: &sat, brightness: &b, alpha: &a) else { return self }
        let turned = (Double(h) + amount + 1).truncatingRemainder(dividingBy: 1)
        return Color(hue: turned, saturation: Double(sat), brightness: Double(b), opacity: Double(a))
    }
}
