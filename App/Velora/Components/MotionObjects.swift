import SwiftUI

// VELORA Motion Objects: small, quiet line illustrations that sit inside Home cards, section headers,
// mixes, Radio and the listening insight. Each is drawn in code (no images, no web views) on a
// 1 × 1 canvas centred on zero, in the theme's own ink and accent.
//
// They cost nothing when still: the frame clock runs only while an object is on screen, the app is
// active, Reduce Motion is off and the device is neither in Low Power Mode nor hot; otherwise one
// still frame is drawn. The clock is held to 12 frames a second — these are slow, small shapes.

enum MotionObjectGroup: CaseIterable { case geometry, wireframe, vinyl, morph, music, lineArt }

enum MotionObjectKind: String, CaseIterable, Identifiable {
    // Abstract geometry
    case orbitRings, hexSpin, triangleStack, diamondPulse, dotGrid
    // Wireframe objects
    case wireCube, wireSphere, wirePyramid, wireCylinder
    // Vinyl
    case vinylRecord, vinylSleeve, tonearmDisc, cassette
    // Morphing shapes
    case morphBlob, morphStar, lissajous, waveRing
    // Musical symbols
    case note, doubleNote, eqBars, headphones, metronome
    // Minimal line art
    case radioTower, soundLine, sparkle, moonOrbit, heartbeat, speakerWaves

    var id: String { rawValue }

    var group: MotionObjectGroup {
        switch self {
        case .orbitRings, .hexSpin, .triangleStack, .diamondPulse, .dotGrid: .geometry
        case .wireCube, .wireSphere, .wirePyramid, .wireCylinder: .wireframe
        case .vinylRecord, .vinylSleeve, .tonearmDisc, .cassette: .vinyl
        case .morphBlob, .morphStar, .lissajous, .waveRing: .morph
        case .note, .doubleNote, .eqBars, .headphones, .metronome: .music
        case .radioTower, .soundLine, .sparkle, .moonOrbit, .heartbeat, .speakerWaves: .lineArt
        }
    }
}

/// Where an object sits decides which families it is picked from.
enum MotionObjectSpot {
    case header, mix, radio, insight, card, tile

    var groups: [MotionObjectGroup] {
        switch self {
        case .header: [.geometry, .lineArt, .wireframe]
        case .mix: [.vinyl, .morph, .music]
        case .radio: [.lineArt, .vinyl, .music]
        case .insight: [.lineArt, .morph, .music]
        case .card: [.morph, .geometry, .wireframe, .vinyl]
        case .tile: [.music, .vinyl, .lineArt]
        }
    }
}

extension MotionObjectKind {
    /// A fresh draw each launch, then steady while the app runs, so an object never changes under the eye.
    private static let salt = Int.random(in: 0..<100_000)

    static func pick(seed: String, spot: MotionObjectSpot) -> MotionObjectKind {
        let pool = allCases.filter { spot.groups.contains($0.group) }
        let hash = seed.unicodeScalars.reduce(5381) { ($0 &* 33) &+ Int($1.value) }
        return pool[abs(hash &+ salt) % pool.count]
    }

    /// Headers carry one only now and then: personal shelves always, the rest one in five.
    static func headerShows(_ title: String) -> Bool {
        let lower = title.lowercased()
        if ["mix", "for you", "discover", "picks", "made for", "daily", "replay", "release", "new "].contains(where: lower.contains) { return true }
        return abs(title.unicodeScalars.reduce(7) { ($0 &* 31) &+ Int($1.value) }) % 5 == 0
    }
}

/// At most this many objects move at once; the rest hold a still frame, so a screen full of them stays cheap.
@MainActor
private enum MotionBudget {
    static let limit = 3
    static var live = 0

    static func take() -> Bool {
        guard live < limit else { return false }
        live += 1
        return true
    }

    static func give() { live = max(0, live - 1) }
}

/// One object, drawn at `size` points square.
struct MotionObject: View {
    let kind: MotionObjectKind
    var size: CGFloat = 44
    /// Nudges the animation's clock so neighbours of one kind don't move in step.
    var phase: Double = 0
    /// One colour for the whole drawing, for placing it on a coloured card; nil takes the theme's ink and accent.
    var tint: Color?

    @Environment(\.appearanceTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var onScreen = false
    @State private var holdsSlot = false

    var body: some View {
        if AppearanceStore.shared.motionObjects {
            let live = onScreen && holdsSlot && scenePhase == .active && !reduceMotion && !PowerState.shared.reduced
            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !live)) { context in
                let time = live ? context.date.timeIntervalSinceReferenceDate * 0.7 + phase : 1.4 + phase
                Canvas(colorMode: .nonLinear, rendersAsynchronously: true) { canvas, canvasSize in
                    var c = canvas
                    let s = min(canvasSize.width, canvasSize.height)
                    c.translateBy(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    c.scaleBy(x: s, y: s)
                    MotionArt.draw(kind, in: &c, t: time, ink: tint?.opacity(0.9) ?? .primary.opacity(0.85), accent: tint ?? theme.accentColor)
                }
            }
            .frame(width: size, height: size)
            .onAppear { onScreen = true; holdsSlot = MotionBudget.take() }
            .onDisappear {
                onScreen = false
                if holdsSlot { MotionBudget.give(); holdsSlot = false }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// An object chosen for a place: the same seed always gets the same one while the app runs.
struct MotionObjectSlot: View {
    let seed: String
    let spot: MotionObjectSpot
    var size: CGFloat = 40
    var tint: Color?

    var body: some View {
        MotionObject(kind: .pick(seed: seed, spot: spot), size: size,
                     phase: Double(abs(seed.unicodeScalars.reduce(3) { ($0 &* 31) &+ Int($1.value) } % 97)) / 10, tint: tint)
    }
}

// MARK: - Drawing

enum MotionArt {
    private static let lw: CGFloat = 0.04

    static func draw(_ kind: MotionObjectKind, in c: inout GraphicsContext, t: Double, ink: Color, accent: Color) {
        let soft = ink.opacity(0.45)
        switch kind {
        case .orbitRings:
            for i in 0..<3 {
                var d = c
                d.rotate(by: .radians(t * 0.5 + Double(i) * .pi / 3))
                stroke(&d, Path(ellipseIn: CGRect(x: -0.42, y: -0.16, width: 0.84, height: 0.32)), i == 0 ? accent : soft)
            }
            let a = t * 1.4
            fill(&c, circle(0.42 * cos(a) * cos(t * 0.5) - 0.16 * sin(a) * sin(t * 0.5),
                            0.42 * cos(a) * sin(t * 0.5) + 0.16 * sin(a) * cos(t * 0.5), 0.05), accent)

        case .hexSpin:
            stroke(&c, poly(regular(6, 0.42, t * 0.4)), ink)
            stroke(&c, poly(regular(6, 0.24, -t * 0.6)), accent)
            fill(&c, circle(0, 0, 0.04), accent)

        case .triangleStack:
            for i in 0..<3 {
                let dir = i % 2 == 0 ? 1.0 : -1.0
                stroke(&c, poly(regular(3, 0.46 - 0.13 * CGFloat(i), t * (0.5 + 0.2 * Double(i)) * dir)), i == 1 ? accent : ink.opacity(0.9 - 0.25 * Double(i)))
            }

        case .diamondPulse:
            for i in 0..<4 {
                let r = 0.1 + 0.1 * CGFloat(i) + 0.025 * CGFloat(sin(t * 1.8 - Double(i) * 0.8))
                stroke(&c, poly(regular(4, r, 0)), i == 1 ? accent : ink.opacity(1 - 0.18 * Double(i)))
            }

        case .dotGrid:
            for ix in 0..<4 {
                for iy in 0..<4 {
                    let wave = 0.5 + 0.5 * sin(t * 2 - Double(ix + iy) * 0.7)
                    fill(&c, circle((CGFloat(ix) - 1.5) * 0.24, (CGFloat(iy) - 1.5) * 0.24, 0.035 + 0.03 * CGFloat(wave)), ix == iy ? accent : ink)
                }
            }

        case .wireCube:
            let v: [(CGFloat, CGFloat, CGFloat)] = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
            let p = v.map { project($0.0 * 0.24, $0.1 * 0.24, $0.2 * 0.24, ay: t * 0.7, ax: 0.5) }
            let edges = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
            for (n, e) in edges.enumerated() { stroke(&c, poly([p[e.0], p[e.1]], closed: false), n < 4 ? accent : ink) }

        case .wireSphere:
            stroke(&c, Path(ellipseIn: CGRect(x: -0.4, y: -0.4, width: 0.8, height: 0.8)), ink)
            for k in 0..<3 {
                let w = 0.4 * abs(CGFloat(cos(t * 0.6 + Double(k) * .pi / 3)))
                stroke(&c, Path(ellipseIn: CGRect(x: -w, y: -0.4, width: 2 * w, height: 0.8)), k == 0 ? accent : soft)
            }
            for lat in [-0.2, 0.0, 0.2] as [CGFloat] {
                let hw = (0.16 - lat * lat).squareRoot()
                stroke(&c, Path(ellipseIn: CGRect(x: -hw, y: lat - 0.05, width: 2 * hw, height: 0.1)), soft, 0.03)
            }

        case .wirePyramid:
            let apex = project(0, -0.4, 0, ay: t * 0.7, ax: 0.35)
            let base = [(-0.3, 0.25, -0.3), (0.3, 0.25, -0.3), (0.3, 0.25, 0.3), (-0.3, 0.25, 0.3)].map {
                project(CGFloat($0.0), CGFloat($0.1), CGFloat($0.2), ay: t * 0.7, ax: 0.35)
            }
            stroke(&c, poly(base), ink)
            for b in base { stroke(&c, poly([apex, b], closed: false), accent) }

        case .wireCylinder:
            stroke(&c, Path(ellipseIn: CGRect(x: -0.3, y: -0.34, width: 0.6, height: 0.18)), ink)
            stroke(&c, Path(ellipseIn: CGRect(x: -0.3, y: 0.16, width: 0.6, height: 0.18)), soft)
            stroke(&c, poly([CGPoint(x: -0.3, y: -0.25), CGPoint(x: -0.3, y: 0.25)], closed: false), ink)
            stroke(&c, poly([CGPoint(x: 0.3, y: -0.25), CGPoint(x: 0.3, y: 0.25)], closed: false), ink)
            let a = t * 0.9
            stroke(&c, poly([CGPoint(x: 0.3 * cos(a), y: -0.25 + 0.09 * sin(a)), CGPoint(x: 0.3 * cos(a), y: 0.25 + 0.09 * sin(a))], closed: false), accent)

        case .vinylRecord:
            record(&c, at: .zero, radius: 0.42, t: t, ink: ink, accent: accent)

        case .vinylSleeve:
            var disc = c
            disc.clip(to: Path(CGRect(x: 0.13, y: -0.5, width: 0.6, height: 1)))
            record(&disc, at: CGPoint(x: 0.1 + 0.07 * CGFloat(sin(t * 1.2)), y: 0), radius: 0.3, t: t, ink: ink, accent: accent)
            stroke(&c, Path(roundedRect: CGRect(x: -0.42, y: -0.3, width: 0.55, height: 0.6), cornerRadius: 0.05), ink)
            fill(&c, circle(-0.15, 0, 0.05), accent)

        case .tonearmDisc:
            record(&c, at: CGPoint(x: -0.06, y: 0.06), radius: 0.34, t: t, ink: ink, accent: accent)
            let swing = 0.04 * CGFloat(sin(t * 0.9))
            stroke(&c, poly([CGPoint(x: 0.36, y: -0.36), CGPoint(x: 0.2 + swing, y: -0.12 + swing), CGPoint(x: 0.04 + swing, y: -0.04)], closed: false), accent)
            stroke(&c, circle(0.36, -0.36, 0.05), ink)

        case .cassette:
            stroke(&c, Path(roundedRect: CGRect(x: -0.42, y: -0.26, width: 0.84, height: 0.52), cornerRadius: 0.07), ink)
            for x in [-0.17, 0.17] as [CGFloat] {
                stroke(&c, circle(x, -0.03, 0.09), accent)
                for s in 0..<3 {
                    let a = t * 2 + Double(s) * 2 * .pi / 3
                    stroke(&c, poly([CGPoint(x: x, y: -0.03), CGPoint(x: x + 0.09 * CGFloat(cos(a)), y: -0.03 + 0.09 * CGFloat(sin(a)))], closed: false), accent, 0.03)
                }
            }
            stroke(&c, poly([CGPoint(x: -0.22, y: 0.26), CGPoint(x: -0.15, y: 0.13), CGPoint(x: 0.15, y: 0.13), CGPoint(x: 0.22, y: 0.26)], closed: false), soft)

        case .morphBlob:
            for (scale, color, offset) in [(1.0, accent, 0.0), (0.6, soft, .pi)] as [(CGFloat, Color, Double)] {
                let n = 2 + 2.6 * (0.5 + 0.5 * sin(t * 0.9 + offset))
                var pts: [CGPoint] = []
                for i in 0..<72 {
                    let a = Double(i) / 72 * 2 * .pi
                    let r = 0.4 * scale * CGFloat(pow(pow(abs(cos(a)), n) + pow(abs(sin(a)), n), -1 / n))
                    let rot = t * 0.3
                    pts.append(CGPoint(x: r * CGFloat(cos(a + rot)), y: r * CGFloat(sin(a + rot))))
                }
                stroke(&c, poly(pts), color)
            }

        case .morphStar:
            for (k, color, dir) in [(5.0, accent, 1.0), (3.0, soft, -1.0)] as [(Double, Color, Double)] {
                let amp = 0.1 * (0.5 + 0.5 * sin(t * 0.8)) + 0.02
                let base = k == 5 ? 0.3 : 0.18
                let pts = (0..<90).map { i -> CGPoint in
                    let a = Double(i) / 90 * 2 * .pi
                    let r = base + amp * cos(k * a - dir * t * 1.2)
                    return CGPoint(x: r * cos(a), y: r * sin(a))
                }
                stroke(&c, poly(pts), color)
            }

        case .lissajous:
            let pts = (0..<160).map { i -> CGPoint in
                let a = Double(i) / 160 * 2 * .pi
                return CGPoint(x: 0.4 * sin(3 * a + t * 0.6), y: 0.4 * sin(2 * a))
            }
            stroke(&c, poly(pts), accent)
            let a = t * 1.2
            fill(&c, circle(0.4 * CGFloat(sin(3 * a + t * 0.6)), 0.4 * CGFloat(sin(2 * a)), 0.045), ink)

        case .waveRing:
            for (base, wob, k, speed, color) in [(0.3, 0.04, 6.0, 2.0, ink), (0.4, 0.03, 5.0, -1.7, accent)] as [(Double, Double, Double, Double, Color)] {
                let pts = (0..<100).map { i -> CGPoint in
                    let a = Double(i) / 100 * 2 * .pi
                    let r = base + wob * sin(k * a + t * speed)
                    return CGPoint(x: r * cos(a), y: r * sin(a))
                }
                stroke(&c, poly(pts), color)
            }

        case .note:
            var d = c
            d.translateBy(x: 0, y: 0.03 * CGFloat(sin(t * 2)))
            d.rotate(by: .radians(0.06 * sin(t * 1.5)))
            noteHead(&d, x: -0.1, y: 0.25, color: accent)
            stroke(&d, poly([CGPoint(x: 0.02, y: 0.22), CGPoint(x: 0.02, y: -0.32)], closed: false), ink)
            var flag = Path()
            flag.move(to: CGPoint(x: 0.02, y: -0.32))
            flag.addCurve(to: CGPoint(x: 0.1, y: -0.02), control1: CGPoint(x: 0.12, y: -0.3), control2: CGPoint(x: 0.3, y: -0.2))
            stroke(&d, flag, ink)

        case .doubleNote:
            for (i, x) in [-0.2, 0.15].enumerated() {
                var d = c
                d.translateBy(x: 0, y: 0.04 * CGFloat(sin(t * 2.2 + Double(i) * .pi)))
                let hy: CGFloat = i == 0 ? 0.25 : 0.15
                noteHead(&d, x: CGFloat(x), y: hy, color: ink)
                stroke(&d, poly([CGPoint(x: CGFloat(x) + 0.12, y: hy - 0.03), CGPoint(x: CGFloat(x) + 0.12, y: i == 0 ? -0.25 : -0.35)], closed: false), ink)
            }
            stroke(&c, poly([CGPoint(x: -0.08, y: -0.25), CGPoint(x: 0.27, y: -0.35)], closed: false), accent, 0.09)

        case .eqBars:
            for i in 0..<5 {
                let h = 0.1 + 0.5 * CGFloat(0.5 + 0.5 * sin(t * 2.2 + Double(i) * 1.1))
                fill(&c, Path(roundedRect: CGRect(x: (CGFloat(i) - 2) * 0.17 - 0.05, y: 0.3 - h, width: 0.1, height: h), cornerRadius: 0.05), i == 2 ? accent : ink)
            }

        case .headphones:
            var band = Path()
            band.addArc(center: CGPoint(x: 0, y: 0.04), radius: 0.32, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            stroke(&c, band, ink)
            let pulse = 0.02 * CGFloat(sin(t * 2.4))
            fill(&c, Path(roundedRect: CGRect(x: -0.4 - pulse, y: 0.04, width: 0.16 + pulse, height: 0.3), cornerRadius: 0.06), accent)
            fill(&c, Path(roundedRect: CGRect(x: 0.24, y: 0.04, width: 0.16 + pulse, height: 0.3), cornerRadius: 0.06), accent)

        case .metronome:
            stroke(&c, poly([CGPoint(x: -0.2, y: 0.4), CGPoint(x: 0.2, y: 0.4), CGPoint(x: 0.1, y: -0.4), CGPoint(x: -0.1, y: -0.4)]), ink)
            let a = 0.5 * sin(t * 2.4)
            let end = CGPoint(x: 0.6 * CGFloat(sin(a)), y: 0.3 - 0.6 * CGFloat(cos(a)))
            stroke(&c, poly([CGPoint(x: 0, y: 0.3), end], closed: false), accent)
            fill(&c, circle(end.x * 0.6, 0.3 + (end.y - 0.3) * 0.6, 0.05), accent)

        case .radioTower:
            stroke(&c, poly([CGPoint(x: -0.14, y: 0.4), CGPoint(x: 0, y: -0.1), CGPoint(x: 0.14, y: 0.4)], closed: false), ink)
            stroke(&c, poly([CGPoint(x: -0.1, y: 0.2), CGPoint(x: 0.1, y: 0.2)], closed: false), soft)
            stroke(&c, poly([CGPoint(x: -0.05, y: 0.05), CGPoint(x: 0.05, y: 0.05)], closed: false), soft)
            fill(&c, circle(0, -0.14, 0.04), accent)
            for i in 0..<3 {
                let phase = (t * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                var arc = Path()
                arc.addArc(center: CGPoint(x: 0, y: -0.14), radius: 0.1 + 0.32 * CGFloat(phase), startAngle: .degrees(-145), endAngle: .degrees(-35), clockwise: false)
                stroke(&c, arc, accent.opacity(1 - phase))
            }

        case .soundLine:
            stroke(&c, poly([CGPoint(x: -0.45, y: 0), CGPoint(x: 0.45, y: 0)], closed: false), ink.opacity(0.2), 0.02)
            let pts = stride(from: -0.45, through: 0.45, by: 0.01).map { x -> CGPoint in
                let env = exp(-pow(x * 3.2, 2))
                return CGPoint(x: x, y: 0.26 * (0.6 + 0.4 * sin(t)) * env * sin(x * 14 - t * 3))
            }
            stroke(&c, poly(pts, closed: false), accent, 0.045)

        case .sparkle:
            var big = c
            big.translateBy(x: -0.05, y: 0.02)
            big.rotate(by: .radians(0.25 * sin(t * 0.8)))
            fill(&big, star4(0.34 * CGFloat(0.85 + 0.15 * sin(t * 1.6))), accent)
            var one = c
            one.translateBy(x: 0.28, y: -0.28)
            fill(&one, star4(0.1 * CGFloat(0.8 + 0.2 * sin(t * 2.1 + 1))), ink)
            var two = c
            two.translateBy(x: 0.3, y: 0.26)
            fill(&two, star4(0.07 * CGFloat(0.8 + 0.2 * sin(t * 1.7 + 2))), ink)

        case .moonOrbit:
            var moon = Path()
            moon.addArc(center: .zero, radius: 0.3, startAngle: .degrees(70), endAngle: .degrees(290), clockwise: false)
            moon.addQuadCurve(to: CGPoint(x: 0.103, y: 0.282), control: CGPoint(x: -0.14, y: 0))
            fill(&c, moon, accent)
            let a = t * 1.0
            stroke(&c, circle(0.1 + 0.34 * CGFloat(cos(a)), 0.14 * CGFloat(sin(a)) - 0.02, 0.04), ink)
            for (i, p) in [CGPoint(x: 0.3, y: -0.3), CGPoint(x: 0.36, y: 0.2), CGPoint(x: -0.4, y: -0.3)].enumerated() {
                fill(&c, circle(p.x, p.y, 0.012 + 0.014 * CGFloat(0.5 + 0.5 * sin(t * 2 + Double(i) * 2))), ink)
            }

        case .heartbeat:
            let pts = stride(from: -0.45, through: 0.45, by: 0.01).map { x -> CGPoint in
                let v = (x + t * 0.25 + 10).truncatingRemainder(dividingBy: 0.6) / 0.6
                let y = -0.3 * exp(-pow((v - 0.45) * 26, 2)) + 0.12 * exp(-pow((v - 0.56) * 26, 2))
                return CGPoint(x: x, y: y)
            }
            stroke(&c, poly(pts, closed: false), accent, 0.045)

        case .speakerWaves:
            stroke(&c, poly([CGPoint(x: -0.4, y: -0.1), CGPoint(x: -0.26, y: -0.1), CGPoint(x: -0.1, y: -0.26), CGPoint(x: -0.1, y: 0.26), CGPoint(x: -0.26, y: 0.1), CGPoint(x: -0.4, y: 0.1)]), ink)
            for i in 0..<3 {
                var arc = Path()
                arc.addArc(center: CGPoint(x: -0.06, y: 0), radius: 0.14 + 0.12 * CGFloat(i), startAngle: .degrees(-45), endAngle: .degrees(45), clockwise: false)
                stroke(&c, arc, accent.opacity(0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2 - Double(i) * 0.9))))
            }
        }
    }

    // MARK: Pieces

    private static func record(_ c: inout GraphicsContext, at centre: CGPoint, radius: CGFloat, t: Double, ink: Color, accent: Color) {
        var d = c
        d.translateBy(x: centre.x, y: centre.y)
        stroke(&d, circle(0, 0, radius), ink)
        stroke(&d, circle(0, 0, radius * 0.72), ink.opacity(0.35), 0.025)
        stroke(&d, circle(0, 0, radius * 0.52), ink.opacity(0.35), 0.025)
        fill(&d, circle(0, 0, radius * 0.24), accent)
        var arc = Path()
        arc.addArc(center: .zero, radius: radius * 0.86, startAngle: .radians(t * 1.2), endAngle: .radians(t * 1.2 + 0.7), clockwise: false)
        stroke(&d, arc, accent.opacity(0.9))
    }

    private static func noteHead(_ c: inout GraphicsContext, x: CGFloat, y: CGFloat, color: Color) {
        var d = c
        d.translateBy(x: x + 0.12, y: y)
        d.rotate(by: .degrees(-20))
        fill(&d, Path(ellipseIn: CGRect(x: -0.13, y: -0.09, width: 0.26, height: 0.18)), color)
    }

    private static func star4(_ r: CGFloat) -> Path {
        var pts: [CGPoint] = []
        for i in 0..<8 {
            let a = Double(i) * .pi / 4 - .pi / 2
            let rad = i % 2 == 0 ? r : r * 0.22
            pts.append(CGPoint(x: rad * CGFloat(cos(a)), y: rad * CGFloat(sin(a))))
        }
        return poly(pts)
    }

    /// A point of a 3D shape turned about the vertical axis and tilted, flattened to the page.
    private static func project(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, ay: Double, ax: Double) -> CGPoint {
        let cy = CGFloat(cos(ay)), sy = CGFloat(sin(ay)), cx = CGFloat(cos(ax)), sx = CGFloat(sin(ax))
        let x1 = x * cy + z * sy
        let z1 = -x * sy + z * cy
        return CGPoint(x: x1, y: y * cx - z1 * sx)
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    private static func poly(_ points: [CGPoint], closed: Bool = true) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }
        if closed { path.closeSubpath() }
        return path
    }

    private static func regular(_ sides: Int, _ radius: CGFloat, _ rotation: Double) -> [CGPoint] {
        (0..<sides).map { i in
            let a = rotation + Double(i) * 2 * .pi / Double(sides) - .pi / 2
            return CGPoint(x: radius * CGFloat(cos(a)), y: radius * CGFloat(sin(a)))
        }
    }

    private static func stroke(_ c: inout GraphicsContext, _ path: Path, _ color: Color, _ width: CGFloat = lw) {
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private static func fill(_ c: inout GraphicsContext, _ path: Path, _ color: Color) {
        c.fill(path, with: .color(color))
    }
}
