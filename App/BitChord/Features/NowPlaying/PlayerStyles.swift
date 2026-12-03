import BitChordCore
import SwiftUI
import Theming

// The twelve Now Playing layouts (PlayerStyle) and the eleven visual presets (VisualPreset).
//
// The layouts restyle the one portrait player rather than replacing it: the artwork's shape and
// size, the backdrop, the deck's surface and whether the cover goes full bleed. The player's
// gestures, its dock transitions, the lyrics and queue panes and every control stay as they are,
// so switching a layout never touches playback.
//
// Every visual here is generated from the artwork's colours. None of it is an official video or
// an analysis of the audio, and the layouts that lean on generated motion say so on screen.

extension PlayerStyle {
    /// The artwork's corner on the card, given its side.
    func sleeveCorner(side: CGFloat) -> CGFloat {
        switch self {
        case .vinyl, .auroraGlass, .nebulaGlass, .crimsonEclipse: side / 2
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
        case .nebulaGlass, .crimsonEclipse: 0.78
        case .pureLiquid, .auroraFlow, .spatialGlass: 0.86
        case .liquidChrome, .liquidEmerald: 0.9
        default: 1
        }
    }

    /// The cover goes edge to edge (the full-bleed banner) on a phone.
    var forcesFullBleed: Bool { self == .cinematic || self == .immersive || self == .mosaicFlow || self == .livingCinema }

    /// The deck stands on a floating glass card.
    var deckOnGlass: Bool {
        switch self {
        case .glass, .mosaicFlow, .auroraGlass, .pureLiquid, .livingCinema, .nebulaGlass, .spatialGlass: true
        default: false
        }
    }

    /// The generated visual engine draws the backdrop.
    var usesVisualEngine: Bool {
        switch self {
        case .aurora, .auroraGlass, .waveform, .pureLiquid, .auroraFlow, .liquidChrome, .nebulaGlass, .liquidEmerald, .spatialGlass, .crimsonEclipse: true
        default: false
        }
    }

    /// Living Cinema draws the current synced line large over the artwork.
    var showsCinemaLyrics: Bool { self == .livingCinema }

    /// Whether the layout draws generated motion of its own (labelled on the player).
    var hasGeneratedMotion: Bool { usesVisualEngine || PlayerSleeveDecoration.moves(self) }

    /// Opens on the lyrics pane.
    var opensLyrics: Bool { self == .lyricsFocus }
}

// MARK: - Backdrop

/// What the style draws over the artwork mesh. Nothing for the mesh-first styles.
struct PlayerStyleBackdrop: View {
    let style: PlayerStyle
    let preset: VisualPreset
    let artwork: String?
    let image: UIImage?
    let main: Bool
    let isPlaying: Bool
    let position: () -> TimeInterval

    var body: some View {
        ZStack {
            switch style {
            case .minimal:
                Color.black
            case .vinyl, .editorial:
                Color.black.opacity(style == .editorial ? 0.55 : 0.35)
            case .lyricsFocus:
                Color.black.opacity(0.35)
            case _ where style.usesVisualEngine:
                ArtworkPaletteReader(artwork: artwork, artPixels: ArtworkSize.row) { palette in
                    VisualPresetView(preset: preset, palette: palette, image: image, isPlaying: isPlaying, position: position)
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

// MARK: - Visual presets

/// One of the eleven generated backdrops, in the artwork's colours.
struct VisualPresetView: View {
    let preset: VisualPreset
    let palette: ArtworkPalette
    var image: UIImage?
    var isPlaying = true
    var position: () -> TimeInterval = { 0 }

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var colors: [Color] {
        [RGB(palette.accent).color, RGB(palette.wash).color, RGB(palette.elevated).color.opacity(0.9), RGB(palette.accent).scaled(0.6, lift: 0.2).color]
    }
    private var base: Color { RGB(palette.background).scaled(0.5).color }

    var body: some View {
        let quality = RenderQuality.effective(AppearanceStore.shared.renderQuality, lowPower: lowPower)
        let animate = motion != .off && scenePhase == .active
        TimelineView(.animation(minimumInterval: quality.frameInterval, paused: !animate)) { context in
            let t = animate ? context.date.timeIntervalSinceReferenceDate * max(motion.amount, 0.3) : 0
            layer(t)
        }
        .clipped()
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func layer(_ t: Double) -> some View {
        switch preset {
        case .livingAurora:
            LivingAurora(colors: colors, base: base)
        case .nebula:
            ZStack {
                LivingAurora(colors: colors, base: .black, energy: 0.4).opacity(0.8)
                stars(t)
            }
        case .liquidWaves:
            waves(t)
        case .ambientGlow:
            glow(t)
        case .cosmicParticles:
            ZStack { base; particles(t) }
        case .silkFlow:
            LivingAurora(colors: colors, base: base, energy: 1.4).blur(radius: 18)
        case .dreamscape:
            ZStack { LivingAurora(colors: colors, base: base, energy: 0.3).blur(radius: 30); bokeh(t) }
        case .chromaticMotion:
            chroma(t)
        case .artworkParallax:
            parallax(t)
        case .cinematicDepth:
            ZStack {
                base
                if let image { Image(uiImage: image).resizable().scaledToFill().blur(radius: 40).scaleEffect(1.3).opacity(0.8) }
                RadialGradient(colors: [.clear, .black.opacity(0.7)], center: .center, startRadius: 80, endRadius: 520)
            }
        case .audioPulse:
            pulse()
        case .liquidReflection:
            reflection(t)
        case .auroraRibbons:
            ribbons(t)
        case .lavaLamp:
            ZStack { base; LavaFrame(t: t, colors: [colors[0], colors[3], colors[1]], dark: true) }
        case .chromeFlow:
            MetalFrame(t: t, tint: colors[0], dark: true)
        case .nebulaSwirl:
            swirl(t)
        case .emeraldTide:
            ZStack { base; OceanFrame(t: t, colors: [RGB(hex: 0x065F46).color, RGB(hex: 0x10B981).color, colors[0], RGB(hex: 0x2DD4BF).color], dark: true) }
        case .spatialLayers:
            panes(t)
        case .eclipseCorona:
            corona(t)
        }
    }

    /// Clear panes at different depths with a band of light gliding across them.
    private func reflection(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [base, colors[1].opacity(0.5), base]),
                startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
            for i in 0..<4 {
                let w = size.width * (0.55 + Double(i) * 0.08)
                let x = size.width * 0.5 + sin(t * 0.07 + Double(i) * 1.6) * size.width * 0.25 - w / 2
                let y = size.height * (0.15 + Double(i) * 0.2) + cos(t * 0.06 + Double(i)) * 20
                let pane = Path(roundedRect: CGRect(x: x, y: y, width: w, height: w * 0.7), cornerRadius: 28)
                ctx.fill(pane, with: .color(.white.opacity(0.05)))
                ctx.stroke(pane, with: .color(.white.opacity(0.18)), lineWidth: 1)
            }
            let sweep = (t / 6).truncatingRemainder(dividingBy: 1)
            let bx = -size.width * 0.5 + sweep * size.width * 2
            var band = Path()
            band.move(to: CGPoint(x: bx, y: 0)); band.addLine(to: CGPoint(x: bx + 120, y: 0))
            band.addLine(to: CGPoint(x: bx - 80, y: size.height)); band.addLine(to: CGPoint(x: bx - 200, y: size.height))
            ctx.fill(band, with: .color(.white.opacity(0.08)))
        }
        .blur(radius: 2)
    }

    /// Aurora curtains: vertical rays whose height and colour sway along the curtain.
    private func ribbons(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            for curtain in 0..<3 {
                let color = colors[curtain]
                for x in stride(from: 0.0, through: size.width, by: 3) {
                    let fold = sin(x / 80 + t * 0.3 + Double(curtain) * 2) * 40 + sin(x / 31 - t * 0.5) * 10
                    let top = size.height * (0.12 + Double(curtain) * 0.1) + fold
                    let height = size.height * (0.28 + 0.12 * sin(x / 140 + t * 0.2 + Double(curtain)))
                    let strength = 0.12 + 0.12 * (0.5 + 0.5 * sin(x / 23 + t * 0.9 + Double(curtain)))
                    ctx.fill(Path(CGRect(x: x, y: top, width: 3, height: height)),
                             with: .linearGradient(Gradient(colors: [color.opacity(0), color.opacity(strength), color.opacity(0)]),
                                                   startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: top + height)))
                }
            }
        }
        .blur(radius: 6)
    }

    /// Glowing dust on a slow spiral round a bright core.
    private func swirl(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            let c = CGPoint(x: size.width / 2, y: size.height * 0.42)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [colors[0].opacity(0.55), colors[1].opacity(0.2), .clear]),
                center: c, startRadius: 0, endRadius: size.width * 0.7))
            for i in 0..<220 {
                let f = Double(i) / 220
                let arm = Double(i % 2) * .pi
                let angle = f * 9 + arm + t * (0.12 - f * 0.06)
                let r = 12 + f * size.width * 0.75
                let p = CGPoint(x: c.x + cos(angle) * r, y: c.y + sin(angle) * r * 0.62)
                let d = 1.2 + (1 - f) * 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y, width: d, height: d)), with: .color(colors[i % 3].opacity(0.25 + 0.6 * (1 - f))))
            }
        }
    }

    /// Translucent panes floating at three depths, the nearer ones moving more.
    private func panes(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [colors[1].opacity(0.6), base]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            for i in 0..<7 {
                let depth = Double(i % 3) + 1
                let w = size.width * (0.22 + 0.1 * depth)
                let x = (Double(i) * 0.37).truncatingRemainder(dividingBy: 1) * size.width + sin(t * 0.05 * depth + Double(i)) * 18 * depth - w / 2
                let y = (Double(i) * 0.61).truncatingRemainder(dividingBy: 1) * size.height + cos(t * 0.04 * depth + Double(i)) * 14 * depth
                let rect = Path(roundedRect: CGRect(x: x, y: y, width: w, height: w * 0.75), cornerRadius: 18)
                ctx.fill(rect, with: .color(colors[i % colors.count].opacity(0.08 * depth)))
                ctx.stroke(rect, with: .color(.white.opacity(0.1 * depth)), lineWidth: 1)
            }
        }
        .blur(radius: 1.5)
    }

    /// A dark disc ringed by a turning corona.
    private func corona(_ t: Double) -> some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * 0.9
            ZStack {
                Color.black
                Circle()
                    .stroke(AngularGradient(colors: [colors[0], .clear, colors[3], .clear, colors[0]], center: .center, angle: .degrees(t * 10)),
                            lineWidth: side * 0.12)
                    .frame(width: side, height: side)
                    .blur(radius: 30)
                Circle().fill(Color.black).frame(width: side * 0.8, height: side * 0.8).blur(radius: 4)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .offset(y: -proxy.size.height * 0.12)
        }
    }

    private func stars(_ t: Double) -> some View {
        Canvas { ctx, size in
            for i in 0..<90 {
                let x = (Double(i) * 97.3).truncatingRemainder(dividingBy: size.width)
                let y = (Double(i) * 53.9 + Double(i * i) * 0.7).truncatingRemainder(dividingBy: size.height)
                let twinkle = 0.35 + 0.65 * abs(sin(t * 0.8 + Double(i)))
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(.white.opacity(twinkle * 0.8)))
            }
        }
    }

    private func waves(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            for band in 0..<4 {
                var path = Path()
                let baseline = size.height * (0.35 + Double(band) * 0.14)
                path.move(to: CGPoint(x: 0, y: size.height))
                for x in stride(from: 0.0, through: size.width, by: 6) {
                    let y = baseline + sin(x / 70 + t * (0.5 + Double(band) * 0.15) + Double(band)) * 26
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                ctx.fill(path, with: .color(colors[band % colors.count].opacity(0.32)))
            }
        }
    }

    private func glow(_ t: Double) -> some View {
        ZStack {
            base
            ForEach(0..<3, id: \.self) { i in
                let breathe = 0.75 + 0.25 * sin(t * 0.6 + Double(i) * 2)
                RadialGradient(colors: [colors[i].opacity(0.75 * breathe), .clear],
                               center: [UnitPoint(x: 0.2, y: 0.25), UnitPoint(x: 0.8, y: 0.45), UnitPoint(x: 0.4, y: 0.85)][i],
                               startRadius: 0, endRadius: 300 * breathe)
            }
        }
    }

    private func particles(_ t: Double) -> some View {
        Canvas { ctx, size in
            for layer in 0..<3 {
                let speed = 8.0 + Double(layer) * 10
                let r = 1.5 + Double(layer) * 1.5
                for i in 0..<36 {
                    let seed = Double(i * 31 + layer * 7)
                    let x = (seed * 41.7 + sin(t * 0.3 + seed) * 20).truncatingRemainder(dividingBy: size.width)
                    let y = size.height - (seed * 23.1 + t * speed).truncatingRemainder(dividingBy: size.height)
                    ctx.fill(Path(ellipseIn: CGRect(x: abs(x), y: y, width: r * 2, height: r * 2)),
                             with: .color(colors[layer].opacity(0.55)))
                }
            }
        }
    }

    private func bokeh(_ t: Double) -> some View {
        Canvas { ctx, size in
            for i in 0..<14 {
                let seed = Double(i) * 71.3
                let x = seed.truncatingRemainder(dividingBy: size.width)
                let y = size.height - (seed * 2.3 + t * 6).truncatingRemainder(dividingBy: size.height + 120) + 60
                let d = 30 + seed.truncatingRemainder(dividingBy: 50)
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(colors[i % colors.count].opacity(0.18)))
            }
        }
        .blur(radius: 6)
    }

    private func chroma(_ t: Double) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            for (k, color) in [colors[0], colors[1]].enumerated() {
                for i in 0..<18 {
                    let y = Double(i) / 18 * size.height + sin(t * 0.4 + Double(i) * 0.6 + Double(k)) * 12 + Double(k) * 3
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 5)), with: .color(color.opacity(0.22)))
                }
            }
        }
        .blur(radius: 2)
    }

    private func parallax(_ t: Double) -> some View {
        GeometryReader { proxy in
            ZStack {
                base
                if let image {
                    ForEach(0..<3, id: \.self) { i in
                        let depth = Double(3 - i)
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .scaleEffect(1.15 + Double(i) * 0.12)
                            .offset(x: sin(t * 0.15 + Double(i)) * 14 * depth, y: cos(t * 0.12 + Double(i)) * 10 * depth)
                            .blur(radius: 26 - Double(i) * 8)
                            .opacity(0.35 + Double(i) * 0.2)
                    }
                }
            }
        }
    }

    /// Follows the playback clock (a slow pulse while playing, still when paused). It is not an
    /// analysis of the audio, and the player labels it as generated.
    private func pulse() -> some View {
        let p = position()
        let beat = isPlaying ? 0.5 + 0.5 * sin(p * .pi) : 0.3
        return ZStack {
            base
            RadialGradient(colors: [colors[0].opacity(0.7 * beat), .clear], center: .center, startRadius: 0, endRadius: 260 + 80 * beat)
        }
    }
}

// MARK: - Sleeve styling

/// What a style adds to the artwork itself: the record's grooves and turn for Vinyl and Aurora
/// Glass, the slow Living Cover drift for the others. Applied inside the sleeve's clip.
struct SleeveStyling: ViewModifier {
    let style: PlayerStyle
    let isPlaying: Bool
    let livingCover: Bool

    @Environment(\.effectiveMotion) private var motion

    func body(content: Content) -> some View {
        let spins = style == .vinyl || style == .auroraGlass
        let drifts = livingCover && !spins && style != .minimal
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !(isPlaying && motion != .off && (spins || drifts)))) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            content
                .scaleEffect(drifts && motion != .off ? 1.04 + 0.03 * sin(t * 0.09 * motion.amount) : 1)
                .offset(x: drifts && motion != .off ? 6 * sin(t * 0.07) : 0, y: drifts && motion != .off ? 4 * cos(t * 0.05) : 0)
                .overlay { if style == .vinyl { grooves } }
                .modifier(SleeveSurface(style: style))
                .rotationEffect(.degrees(spins && motion != .off ? (t * 33.3 / 60 * 360 * 0.25).truncatingRemainder(dividingBy: 360) : 0))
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

// MARK: - Waveform

/// The Waveform layout's centrepiece: a bar field that fills with playback progress. The bar
/// heights are generated from the track id (no audio analysis exists here); the player's
/// "Generated motion" badge labels it.
struct GeneratedWaveform: View {
    let seed: String
    let progress: Double
    let tint: Color

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let count = 56
                let gap: CGFloat = 2
                let w = (proxy.size.width - gap * CGFloat(count - 1)) / CGFloat(count)
                HStack(alignment: .center, spacing: gap) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule()
                            .fill(Double(i) / Double(count) <= progress ? tint : Color.white.opacity(0.25))
                            .frame(width: w, height: proxy.size.height * height(i))
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 30)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Generated waveform, \(Int(progress * 100)) percent played")
    }

    private func height(_ i: Int) -> CGFloat {
        var h: UInt64 = 1469598103934665603
        for b in "\(seed)#\(i)".utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return 0.2 + CGFloat(h % 1000) / 1000 * 0.8
    }
}

// MARK: - Switcher

/// Switches the player layout and the visual preset in place, from the player.
struct PlayerStyleSwitcher: View {
    @Bindable var appearance: AppearanceStore

    var body: some View {
        Menu {
            Picker("Player layout", selection: $appearance.playerStyle.animation(Motion.expand)) {
                ForEach(PlayerStyle.allCases) { style in
                    Label(style.title, systemImage: style.symbol).tag(style)
                }
            }
            if appearance.playerStyle.usesVisualEngine {
                Picker("Visual preset", selection: $appearance.visualPreset) {
                    ForEach(VisualPreset.allCases) { preset in Text(preset.title).tag(preset) }
                }
            }
            Toggle("Living Cover", isOn: $appearance.livingCover)
        } label: {
            Image(systemName: appearance.playerStyle.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .glassSurface(in: Circle(), interactive: true)
        }
        .accessibilityLabel("Player layout, \(appearance.playerStyle.title)")
        .accessibilityIdentifier("nowPlaying.layoutSwitcher")
    }
}
