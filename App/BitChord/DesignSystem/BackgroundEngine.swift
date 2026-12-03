import BitChordCore
import SwiftUI
import Theming

// The background engine (Phase 3.3): the ten backgrounds behind every tab.
//
// Every moving background here is generated motion. It is drawn from the theme's colours (Artwork
// Fusion: the playing cover's), from the clock alone; nothing listens to or analyses the audio.
// Motion holds a still frame under Reduce Motion, Motion off and Low Power Mode, while the app is
// not active, while the tab is not on screen and while Now Playing covers the window.

/// The background behind every tab. Static is the theme's own still canvas, and the default.
enum AppBackground: String, CaseIterable, Identifiable, Sendable {
    case themeCanvas, livingAurora, liquidLava, liquidMetal, oceanFlow, cosmicDrift, artworkFusion, dreamFlow, silkMotion, pureBlack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .themeCanvas: "Static"
        case .livingAurora: "Living Aurora"
        case .liquidLava: "Liquid Lava"
        case .liquidMetal: "Liquid Metal"
        case .oceanFlow: "Ocean Flow"
        case .cosmicDrift: "Cosmic Drift"
        case .artworkFusion: "Artwork Fusion"
        case .dreamFlow: "Dream Flow"
        case .silkMotion: "Silk Motion"
        case .pureBlack: "Pure OLED Black"
        }
    }

    var summary: String {
        switch self {
        case .themeCanvas: "Your theme's still canvas. No motion."
        case .livingAurora: "Slow fields of light in your accent, drifting behind every screen."
        case .liquidLava: "Warm molten blobs that rise, merge and part."
        case .liquidMetal: "A flowing chrome surface with travelling highlights."
        case .oceanFlow: "Layered swells with caustic light running through them."
        case .cosmicDrift: "Nebula clouds and a star field drifting in three depths."
        case .artworkFusion: "The playing cover, melted into a slow wash of its colours."
        case .dreamFlow: "Soft pastel haze and rising bokeh."
        case .silkMotion: "Satin folds that ripple and catch the light."
        case .pureBlack: "True black everywhere. Still, and lightest on OLED and battery."
        }
    }

    var symbol: String {
        switch self {
        case .themeCanvas: "square.fill"
        case .livingAurora: "sparkles"
        case .liquidLava: "flame"
        case .liquidMetal: "circle.hexagongrid"
        case .oceanFlow: "water.waves"
        case .cosmicDrift: "moon.stars"
        case .artworkFusion: "photo.artframe"
        case .dreamFlow: "cloud"
        case .silkMotion: "wind"
        case .pureBlack: "circle.fill"
        }
    }

    /// Whether the background replaces the pages' own canvas (the pages turn clear over it).
    var isGlobal: Bool { self != .themeCanvas }

    /// Whether it moves (generated motion). Static and Pure OLED Black never do.
    var moves: Bool { self != .themeCanvas && self != .pureBlack }

    /// Drawn for a dark window only: Pure OLED Black pins the app dark, or its text would be black on black.
    var forcesDark: Bool { self == .pureBlack }
}

/// The background controls, all persisted (AppearanceStore).
struct BackgroundTuning: Equatable, Sendable {
    /// 0.25…2: how fast the motion runs.
    var speed: Double = 1
    /// 0.5…1.5: how bright the colour layers are.
    var brightness: Double = 1
    /// 0…1: how strong the colour is over the canvas.
    var intensity: Double = 0.7

    static let speedRange: ClosedRange<Double> = 0.25...2
    static let brightnessRange: ClosedRange<Double> = 0.5...1.5
    static let intensityRange: ClosedRange<Double> = 0...1
}

/// The background behind every tab, drawn behind each tab's navigation stack. `active` is false
/// while the tab is not the selected one, which holds the motion.
struct GlobalBackdrop: View {
    let background: AppBackground
    var active = true
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player

    var body: some View {
        let store = AppearanceStore.shared
        // Hidden behind a fully open Now Playing: nothing to animate for.
        let covered = router.nowPlaying.isPresented && router.nowPlaying.fraction >= 1 && !router.nowPlaying.isMoving
        BackgroundCanvas(background: background, tuning: store.backgroundTuning, accent: theme.accentColor,
                         canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                         dark: colorScheme == .dark, artwork: player.currentSong?.thumbnailUrl,
                         running: active && !covered)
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
    /// False holds a still frame (tab hidden, player covering).
    var running = true

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase
    private var power: PowerState { .shared }

    var body: some View {
        let animate = Self.animates(background, running: running, motion: motion, active: scenePhase == .active, lowPower: power.lowPower)
        let quality = RenderQuality.effective(AppearanceStore.shared.renderQuality, lowPower: power.lowPower)
        ZStack {
            base
            switch background {
            case .themeCanvas, .pureBlack:
                EmptyView()
            case .artworkFusion:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    ArtworkFusionLayer(artwork: artwork, colors: [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color, accent],
                                       base: dark ? RGB(palette.background).scaled(0.45).color : canvas,
                                       animate: animate, speed: tuning.speed * max(motion.amount, 0.3), interval: quality.frameInterval)
                }
                .opacity(layerOpacity)
            default:
                TimelineView(.animation(minimumInterval: quality.frameInterval, paused: !animate)) { context in
                    // Seconds on the shared clock, so every tab's copy draws the same frame at once.
                    let t = animate ? context.date.timeIntervalSinceReferenceDate * tuning.speed * max(motion.amount, 0.3) : 20
                    BackgroundLayer(background: background, t: t, accent: accent, canvas: canvas, dark: dark)
                }
                .opacity(layerOpacity)
            }
        }
        .brightness(background.moves ? (tuning.brightness - 1) * (dark ? 0.22 : 0.12) : 0)
        .clipped()
        .accessibilityHidden(true)
    }

    /// Whether a background moves now: only a moving one, on screen, in an active scene, with motion
    /// allowed (Reduce Motion arrives as `.off`) and Low Power Mode off. Otherwise it holds a still frame.
    nonisolated static func animates(_ background: AppBackground, running: Bool, motion: MotionIntensity, active: Bool, lowPower: Bool) -> Bool {
        background.moves && running && motion != .off && active && !lowPower
    }

    private var base: Color { background == .pureBlack ? .black : canvas }

    /// Intensity over the canvas; light windows take the colour more gently so dark text stays legible.
    private var layerOpacity: Double {
        let i = 0.25 + 0.75 * tuning.intensity
        return dark ? i : i * 0.55
    }
}

// MARK: - The layers

/// One frame of a clock-driven background at time `t` (seconds, already scaled by speed).
private struct BackgroundLayer: View {
    let background: AppBackground
    let t: Double
    let accent: Color
    let canvas: Color
    let dark: Bool

    var body: some View {
        switch background {
        case .livingAurora:
            AuroraFrame(t: t * 0.12, colors: [accent, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color, RGB(hex: 0x22D3A6).color], base: .clear)
        case .liquidLava: LavaFrame(t: t, colors: [RGB(hex: 0xFF4D1A).color, RGB(hex: 0xFF9F1C).color, accent], dark: dark)
        case .liquidMetal: MetalFrame(t: t, tint: accent, dark: dark)
        case .oceanFlow: OceanFrame(t: t, colors: [RGB(hex: 0x0E7490).color, RGB(hex: 0x0EA5E9).color, RGB(hex: 0x2DD4BF).color, accent], dark: dark)
        case .cosmicDrift: CosmicFrame(t: t, colors: [RGB(hex: 0x6D28D9).color, RGB(hex: 0xDB2777).color, RGB(hex: 0x1D4ED8).color, accent], dark: dark)
        case .dreamFlow: DreamFrame(t: t, colors: [RGB(hex: 0xF9A8D4).color, RGB(hex: 0xC4B5FD).color, RGB(hex: 0xFDBA74).color, accent])
        case .silkMotion: SilkFrame(t: t, colors: [accent, RGB(hex: 0xE9D5FF).color, RGB(hex: 0xFBCFE8).color], dark: dark)
        case .themeCanvas, .pureBlack, .artworkFusion: Color.clear
        }
    }
}

/// The Living Aurora mesh at a given phase (shared with LivingAurora's look).
struct AuroraFrame: View {
    let t: Double
    let colors: [Color]
    var base: Color = .clear

    var body: some View {
        let p = (0..<4).map { colors[$0 % max(colors.count, 1)] }
        if #available(iOS 18.0, *) {
            let w = { (phase: Double, amount: Double) -> Float in Float(0.5 + sin(t + phase) * amount) }
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [w(0.0, 0.18), 0], [1, 0],
                    [0, w(1.3, 0.16)], [w(2.1, 0.2), w(0.7, 0.2)], [1, w(2.9, 0.16)],
                    [0, 1], [w(3.7, 0.18), 1], [1, 1],
                ],
                colors: [
                    base, p[0].opacity(0.85), base,
                    p[1].opacity(0.7), p[2].opacity(0.9), p[3].opacity(0.6),
                    base, p[0].opacity(0.55), base,
                ]
            )
        } else {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    RadialGradient(colors: [p[i].opacity(0.7), .clear],
                                   center: UnitPoint(x: 0.5 + sin(t + Double(i) * 2.1) * 0.3, y: 0.3 + cos(t + Double(i) * 2.1) * 0.25),
                                   startRadius: 0, endRadius: 360)
                }
            }
        }
    }
}

/// Liquid Lava: metaballs. Blurred discs through an alpha threshold merge into molten shapes.
struct LavaFrame: View {
    let t: Double
    let colors: [Color]
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            // A warm under-glow so the blobs sit in heat rather than on a flat canvas.
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [colors[0].opacity(dark ? 0.35 : 0.2), .clear]),
                                           center: CGPoint(x: size.width * 0.5, y: size.height), startRadius: 0, endRadius: size.height * 0.8))
            for (layer, color) in colors.prefix(3).enumerated() {
                // Threshold over blur, applied to an inner layer: the discs melt into one molten shape.
                ctx.drawLayer { outer in
                    outer.addFilter(.alphaThreshold(min: 0.5, color: color.opacity(layer == 2 ? 0.28 : 0.4)))
                    outer.addFilter(.blur(radius: 24))
                    outer.drawLayer { blobs in
                    for i in 0..<5 {
                        let seed = Double(i * 3 + layer * 17)
                        // Each blob rises and sinks on its own slow cycle, swaying as it goes.
                        let cycle = (t * (0.035 + Double(i % 3) * 0.012) + seed * 0.13).truncatingRemainder(dividingBy: 1)
                        let y = size.height * (1.15 - 1.3 * (0.5 - 0.5 * cos(cycle * 2 * .pi)))
                        let x = size.width * (0.12 + 0.76 * ((seed * 0.618).truncatingRemainder(dividingBy: 1))) + sin(t * 0.3 + seed) * 30
                        let r = 46 + 34 * (0.5 + 0.5 * sin(seed + t * 0.2))
                        blobs.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2 * 1.15)), with: .color(.white))
                    }
                }
                }
            }
        }
    }
}

/// Liquid Metal: a chrome surface — bands of steel light flowing across a dark mirror.
struct MetalFrame: View {
    let t: Double
    let tint: Color
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            let steel: [Color] = dark
                ? [Color(white: 0.06), Color(white: 0.55), Color(white: 0.12), Color(white: 0.85), Color(white: 0.08)]
                : [Color(white: 0.72), Color(white: 0.98), Color(white: 0.6), Color(white: 1), Color(white: 0.7)]
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: steel),
                startPoint: CGPoint(x: 0, y: size.height * (0.2 + 0.1 * sin(t * 0.2))), endPoint: CGPoint(x: size.width, y: size.height * 0.8)))
            // Molten folds: wide soft curves whose light travels along them.
            for band in 0..<7 {
                var path = Path()
                let base = size.height * (Double(band) + 0.5) / 7
                let phase = t * (0.22 + Double(band % 3) * 0.05) + Double(band) * 1.7
                path.move(to: CGPoint(x: -20, y: base))
                for x in stride(from: -20.0, through: size.width + 20, by: 8) {
                    let y = base + sin(x / 90 + phase) * 34 + sin(x / 37 - phase * 1.3) * 9
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                let light = dark ? Color.white.opacity(0.22) : Color.white.opacity(0.6)
                let shade = dark ? Color.black.opacity(0.5) : Color.black.opacity(0.12)
                ctx.stroke(path, with: .color(band.isMultiple(of: 2) ? light : shade), style: StrokeStyle(lineWidth: 26, lineCap: .round))
            }
            // A faint tint of the accent pooled in one corner, drifting.
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [tint.opacity(0.28), .clear]),
                center: CGPoint(x: size.width * (0.5 + 0.4 * sin(t * 0.1)), y: size.height * 0.3), startRadius: 0, endRadius: size.width))
        }
        .blur(radius: 14)
    }
}

/// Ocean Flow: layered swells with caustic light threading through the water.
struct OceanFrame: View {
    let t: Double
    let colors: [Color]
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [colors[0].opacity(dark ? 0.15 : 0.08), colors[0].opacity(dark ? 0.55 : 0.25)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            for band in 0..<5 {
                var path = Path()
                let baseline = size.height * (0.28 + Double(band) * 0.15)
                let speed = 0.25 + Double(band) * 0.08
                path.move(to: CGPoint(x: 0, y: size.height))
                for x in stride(from: 0.0, through: size.width + 6, by: 6) {
                    let y = baseline + sin(x / (110 - Double(band) * 10) + t * speed + Double(band)) * (18 + Double(band) * 4)
                        + sin(x / 41 - t * speed * 1.7) * 5
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                ctx.fill(path, with: .color(colors[band % colors.count].opacity(0.22)))
            }
            // Caustics: thin bright filaments that wander.
            for i in 0..<14 {
                var path = Path()
                let y0 = size.height * (0.2 + Double(i) * 0.055)
                path.move(to: CGPoint(x: 0, y: y0))
                for x in stride(from: 0.0, through: size.width, by: 10) {
                    path.addLine(to: CGPoint(x: x, y: y0 + sin(x / 23 + t * 0.6 + Double(i) * 2.3) * 7 + sin(x / 9 - t * 0.9) * 2))
                }
                ctx.stroke(path, with: .color(.white.opacity(dark ? 0.06 : 0.18)), lineWidth: 1.2)
            }
        }
        .blur(radius: 1.5)
    }
}

/// Cosmic Drift: drifting nebula light and a star field in three parallax depths.
struct CosmicFrame: View {
    let t: Double
    let colors: [Color]
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            for i in 0..<4 {
                let c = CGPoint(x: size.width * (0.5 + 0.42 * sin(t * 0.03 + Double(i) * 1.9)),
                                y: size.height * (0.5 + 0.4 * cos(t * 0.025 + Double(i) * 2.6)))
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [colors[i].opacity(0.45), .clear]),
                    center: c, startRadius: 0, endRadius: size.width * 0.75))
            }
            let star = dark ? Color.white : colors[0]
            for depth in 0..<3 {
                let drift = t * (3 + Double(depth) * 5)
                let r = 0.6 + Double(depth) * 0.55
                for i in 0..<(70 - depth * 18) {
                    let seed = Double(i * 7919 + depth * 104_729)
                    let x = (seed.truncatingRemainder(dividingBy: 997) / 997 * size.width + drift).truncatingRemainder(dividingBy: size.width)
                    let y = (seed.truncatingRemainder(dividingBy: 787) / 787 * size.height + drift * 0.35).truncatingRemainder(dividingBy: size.height)
                    let twinkle = 0.4 + 0.6 * abs(sin(t * 0.7 + seed))
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(star.opacity(twinkle * (dark ? 0.85 : 0.5))))
                }
            }
        }
    }
}

/// Dream Flow: pastel haze with bokeh rising through it.
struct DreamFrame: View {
    let t: Double
    let colors: [Color]

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                for i in 0..<5 {
                    let c = CGPoint(x: size.width * (0.5 + 0.45 * sin(t * 0.05 + Double(i) * 1.3)),
                                    y: size.height * (0.5 + 0.45 * sin(t * 0.04 + Double(i) * 2.2)))
                    let r = size.width * (0.45 + 0.1 * sin(t * 0.1 + Double(i)))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(colors[i % colors.count].opacity(0.35)))
                }
            }
            .blur(radius: 60)
            Canvas { ctx, size in
                for i in 0..<16 {
                    let seed = Double(i) * 71.3
                    let x = (seed * 3.1).truncatingRemainder(dividingBy: size.width) + sin(t * 0.2 + seed) * 18
                    let y = size.height + 60 - (seed * 2.3 + t * 9).truncatingRemainder(dividingBy: size.height + 120)
                    let d = 24 + seed.truncatingRemainder(dividingBy: 46)
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(colors[i % colors.count].opacity(0.3)))
                }
            }
            .blur(radius: 7)
        }
    }
}

/// Silk Motion: many fine threads folding together into satin, catching a moving light.
struct SilkFrame: View {
    let t: Double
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
                    let fold = sin(x / 120 + t * 0.18 + f * 3.2) * 60 + sin(x / 53 - t * 0.27 + f * 6) * 14
                    path.addLine(to: CGPoint(x: x, y: y0 + fold * (0.6 + f)))
                }
                // The light moves along the cloth: threads near its crest are brighter.
                let sheen = 0.5 + 0.5 * sin(f * 9 - t * 0.5)
                let color = colors[i % colors.count]
                ctx.stroke(path, with: .color(color.opacity((dark ? 0.08 : 0.12) + 0.22 * sheen)), lineWidth: 1.6)
            }
        }
        .blur(radius: 1.2)
    }
}

/// Artwork Fusion: the playing cover, enlarged, blurred and drifting under a mesh of its colours.
private struct ArtworkFusionLayer: View {
    let artwork: String?
    let colors: [Color]
    let base: Color
    let animate: Bool
    let speed: Double
    let interval: Double

    var body: some View {
        TimelineView(.animation(minimumInterval: interval, paused: !animate)) { context in
            let t = animate ? context.date.timeIntervalSinceReferenceDate * speed : 20
            ZStack {
                base
                if artwork != nil {
                    ArtworkImage(artwork, pixels: ArtworkSize.row, cornerRadius: 0)
                        .scaleEffect(1.6 + 0.12 * sin(t * 0.05))
                        .rotationEffect(.degrees(sin(t * 0.03) * 12))
                        .offset(x: sin(t * 0.04) * 40, y: cos(t * 0.035) * 60)
                        .blur(radius: 50)
                        .opacity(0.75)
                }
                AuroraFrame(t: t * 0.1, colors: colors, base: .clear).opacity(0.65)
            }
        }
    }
}

// MARK: - Liquid surfaces

/// A moving glass reflection: a soft band of light that sweeps across the surface, and a rim
/// highlight that travels round its edge. Generated motion; still under Reduce Motion, Motion off
/// and Low Power Mode.
///
/// Driven by repeating Core Animation animations rather than a per-frame clock: a shelf of cards
/// each re-rendering at 30 fps cost most of a core (measured: Pure Liquid Home ≈ 88 % CPU in the
/// simulator); the render server runs these without touching the view graph.
struct LiquidSheen<S: Shape>: ViewModifier {
    let shape: S
    var strength: Double = 1
    /// Offsets the cycle, so neighbouring cards don't flash in unison.
    var phase: Double = 0
    /// False draws the still highlight only: shelves sweep their lead card and keep the rest
    /// still, so a scrolling row doesn't run a repeating animation per card.
    var moving = true

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.colorScheme) private var colorScheme
    @State private var swept = false
    @State private var turned = false

    private var animate: Bool { moving && motion != .off && !PowerState.shared.lowPower }

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                let diagonal = (w * w + h * h).squareRoot()
                let light = colorScheme == .dark ? 0.32 : 0.55
                ZStack {
                    LinearGradient(colors: [.clear, .white.opacity(light * strength), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: w * 0.45, height: diagonal * 1.2)
                        .rotationEffect(.degrees(22))
                        // At rest (no motion) the band sits a third of the way in, as a still highlight.
                        .offset(x: animate ? (swept ? w * 1.15 : -w * 1.15) : -w * 0.2)
                    AngularGradient(colors: [.white.opacity(0.75 * strength), .clear, .white.opacity(0.25 * strength), .clear, .white.opacity(0.75 * strength)],
                                    center: .center)
                        .frame(width: diagonal, height: diagonal)
                        .rotationEffect(.degrees(phase * 360 + (turned ? 360 : 0)))
                        .frame(width: w, height: h)
                        .mask(shape.stroke(lineWidth: 1.2))
                }
                .frame(width: w, height: h)
            }
            .clipShape(shape)
            .blendMode(.plusLighter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { run(animate) }
            .onChange(of: animate) { _, now in run(now) }
        }
    }

    private func run(_ on: Bool) {
        // Stopping: back to rest without an animation, which also cancels the repeating one.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { swept = false; turned = false }
        guard on else { return }
        let speed = max(motion.amount, 0.5)
        withAnimation(.linear(duration: 4.5 / speed).delay(2.5 / speed + phase * 3).repeatForever(autoreverses: false)) { swept = true }
        withAnimation(.linear(duration: 15 / speed).repeatForever(autoreverses: false)) { turned = true }
    }
}

/// A polished chrome rim: a steel gradient stroke whose highlight turns slowly round the shape
/// (a repeating Core Animation rotation, held still without motion).
struct ChromeRim<S: Shape>: ViewModifier {
    let shape: S
    var width: CGFloat = 2

    @Environment(\.effectiveMotion) private var motion
    @State private var turned = false

    private var animate: Bool { motion != .off && !PowerState.shared.lowPower }

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                let diagonal = (proxy.size.width * proxy.size.width + proxy.size.height * proxy.size.height).squareRoot()
                AngularGradient(colors: [Color(white: 0.95), Color(white: 0.35), Color(white: 0.8), Color(white: 0.2), Color(white: 1), Color(white: 0.4), Color(white: 0.95)],
                                center: .center)
                    .frame(width: diagonal, height: diagonal)
                    .rotationEffect(.degrees(turned ? 360 : 0))
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .mask(shape.stroke(lineWidth: width))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { run(animate) }
            .onChange(of: animate) { _, now in run(now) }
        }
    }

    private func run(_ on: Bool) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { turned = false }
        guard on else { return }
        withAnimation(.linear(duration: 20 / max(motion.amount, 0.5)).repeatForever(autoreverses: false)) { turned = true }
    }
}

extension View {
    /// A moving glass reflection over the view, clipped to `shape`.
    func liquidSheen(in shape: some Shape, strength: Double = 1, phase: Double = 0, moving: Bool = true) -> some View {
        modifier(LiquidSheen(shape: shape, strength: strength, phase: phase, moving: moving))
    }

    /// A polished chrome rim round `shape`.
    func chromeRim(in shape: some Shape, width: CGFloat = 2) -> some View {
        modifier(ChromeRim(shape: shape, width: width))
    }
}
