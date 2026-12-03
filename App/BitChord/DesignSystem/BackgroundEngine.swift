import BitChordCore
import SwiftUI
import Theming

// The background engine (Phase 4.1): five still backgrounds behind every tab.
//
// Nothing here moves or redraws on a clock. Each background is drawn once for its size and colours
// (flattened into one bitmap where it has blur), so an idle screen costs nothing to keep up. Artwork
// Adaptive follows the playing cover with a brief cross-fade when the song changes.

/// The background behind every tab. Theme Default is the theme's own canvas, and the default.
enum AppBackground: String, CaseIterable, Identifiable, Sendable {
    case themeCanvas, pureBlack, silk, liquidMetal, artworkAdaptive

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
        case .themeCanvas: "Theme Default"
        case .pureBlack: "Pure OLED Black"
        case .silk: "Silk"
        case .liquidMetal: "Liquid Metal"
        case .artworkAdaptive: "Artwork Adaptive"
        }
    }

    var summary: String {
        switch self {
        case .themeCanvas: "Your theme's own canvas."
        case .pureBlack: "True black everywhere. Lightest on OLED and battery."
        case .silk: "Soft satin folds in your accent, held still."
        case .liquidMetal: "A brushed, polished steel surface."
        case .artworkAdaptive: "A still wash of the playing cover's colours, changing with the song."
        }
    }

    var symbol: String {
        switch self {
        case .themeCanvas: "square.fill"
        case .pureBlack: "circle.fill"
        case .silk: "wind"
        case .liquidMetal: "circle.hexagongrid"
        case .artworkAdaptive: "photo.artframe"
        }
    }

    /// Whether the background replaces the pages' own canvas (the pages turn clear over it).
    var isGlobal: Bool { self != .themeCanvas }

    /// Drawn for a dark window only: Pure OLED Black pins the app dark, or its text would be black on black.
    var forcesDark: Bool { self == .pureBlack }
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

    var body: some View {
        ZStack {
            background == .pureBlack ? Color.black : canvas
            switch background {
            case .themeCanvas, .pureBlack:
                EmptyView()
            case .silk:
                SilkStill(colors: [accent, RGB(hex: 0xE9D5FF).color, RGB(hex: 0xFBCFE8).color], dark: dark)
                    .opacity(layerOpacity)
            case .liquidMetal:
                MetalStill(tint: accent, dark: dark)
                    .opacity(layerOpacity)
            case .artworkAdaptive:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    AdaptiveWash(colors: [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color],
                                 base: dark ? RGB(palette.background).scaled(0.45).color : canvas)
                        // A brief cross-fade when the song (and so the palette) changes.
                        .animation(.easeInOut(duration: 0.6), value: palette)
                }
                .opacity(layerOpacity)
            }
        }
        .brightness(background == .themeCanvas || background == .pureBlack ? 0 : (tuning.brightness - 1) * (dark ? 0.22 : 0.12))
        .clipped()
        .accessibilityHidden(true)
    }

    /// Intensity over the canvas; light windows take the colour more gently so dark text stays legible.
    private var layerOpacity: Double {
        let i = 0.25 + 0.75 * tuning.intensity
        return dark ? i : i * 0.55
    }
}

// MARK: - The still layers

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
        content.overlay {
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
