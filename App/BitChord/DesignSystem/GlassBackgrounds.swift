import SwiftUI
import Theming

// The dark backgrounds: soft blurred colour, glossy liquid, deep gradients and patterns. Still,
// like every background: each is drawn once for its size.

extension AppBackground {
    /// One of the pictures in this file: dark by design, drawn over its own base colour rather
    /// than the theme's canvas.
    var isDarkArt: Bool {
        switch self {
        case .violetHaze, .twilightBlur, .liquidViolet, .liquidOcean, .liquidSunset,
             .midnight, .deepPurple, .sunset, .forest, .starfield, .waves, .grain,
             .bokeh, .contour, .retroGrid, .vinylRings, .constellation, .sakura, .honeycomb, .rain: true
        default: false
        }
    }

    /// The base colour, then the colours laid over it.
    var artColors: [UInt32] {
        switch self {
        case .violetHaze: [0x1E1836, 0x2C4C7E, 0x8A3FAE, 0xA85A88, 0x4A3896]
        case .twilightBlur: [0x2E3266, 0x6577D6, 0x8E56A0, 0x4660C4, 0xA0648C]
        case .liquidViolet: [0x140A26, 0x7C3AED, 0xC026D3, 0x4F46E5]
        case .liquidOcean: [0x04111F, 0x0EA5E9, 0x14B8A6, 0x2563EB]
        case .liquidSunset: [0x1C0A14, 0xF97316, 0xDB2777, 0x7C3AED]
        case .midnight: [0x060914, 0x17265E, 0x3B5BDB]
        case .deepPurple: [0x0D0618, 0x3C1766, 0x9D4EDD]
        case .sunset: [0x170B26, 0x6B234A, 0xC2562E]
        case .forest: [0x040D08, 0x123D2A, 0x2F9E6B]
        case .starfield: [0x05060F, 0x1B1F4A, 0x4C2A6E]
        case .waves: [0x0A0D22, 0x2742A8, 0x6D3FC4, 0x2A8FB8]
        case .bokeh: [0x100B1E, 0xF472B6, 0x818CF8, 0xFBBF24, 0x22D3EE]
        case .contour: [0x061417, 0x2DD4BF, 0x38BDF8]
        case .retroGrid: [0x0E0620, 0xFF8A3D, 0xFF2E93, 0x7C4DFF]
        case .vinylRings: [0x0B0B10, 0xC084FC, 0x60A5FA]
        case .constellation: [0x070A18, 0x93C5FD, 0x6D28D9]
        case .sakura: [0x1E0E1C, 0xFBB6CE, 0xF472B6, 0x6B2150]
        case .honeycomb: [0x120D06, 0xF59E0B, 0x92400E]
        case .rain: [0x07111C, 0x7DB9E8, 0x1E3A5F]
        default: [0x121016, 0x3A2F4D, 0x5B4A5E]
        }
    }
}

struct DarkArtBackdrop: View {
    let background: AppBackground
    /// The person's own colours, in the order of ``AppBackground/artColors``.
    var colors: [UInt32]?

    var body: some View {
        let colors = (self.colors ?? background.artColors).map { RGB(hex: $0).color }
        let layers = Array(colors.dropFirst())
        switch background {
        case .violetHaze, .twilightBlur: HazeStill(colors: layers)
        case .liquidViolet, .liquidOcean, .liquidSunset: GlossStill(colors: layers)
        case .starfield: StarStill(colors: layers)
        case .waves: WaveStill(colors: layers)
        case .grain: GrainStill(colors: layers)
        case .bokeh: BokehStill(colors: layers)
        case .contour: ContourStill(colors: layers)
        case .retroGrid: RetroGridStill(colors: layers)
        case .vinylRings: VinylStill(colors: layers)
        case .constellation: ConstellationStill(colors: layers)
        case .sakura: SakuraStill(colors: layers)
        case .honeycomb: HoneycombStill(colors: layers)
        case .rain: RainStill(colors: layers)
        default: DeepGradient(base: colors[0], mid: layers[0], glow: layers[1])
        }
    }
}

/// Frosted glass over colour: big soft shapes, blurred until only their light is left.
private struct HazeStill: View {
    let colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            Canvas { ctx, size in
                // Centre and radii as fractions of the width and height, then the colour.
                let shapes: [(CGFloat, CGFloat, CGFloat, CGFloat, Int)] = [
                    (0.25, 0.04, 0.65, 0.16, 0), (0.78, 0.2, 0.4, 0.2, 1), (0.12, 0.4, 0.38, 0.2, 3),
                    (0.58, 0.46, 0.24, 0.24, 2), (0.92, 0.66, 0.5, 0.18, 0), (0.3, 0.8, 0.55, 0.2, 1),
                    (0.8, 0.96, 0.45, 0.14, 2),
                ]
                for (x, y, rx, ry, color) in shapes {
                    let rect = CGRect(x: size.width * (x - rx), y: size.height * (y - ry),
                                      width: size.width * rx * 2, height: size.height * ry * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(colors[color % colors.count].opacity(0.85)))
                }
            }
            .blur(radius: proxy.size.width * 0.14)
            .drawingGroup()
        }
    }
}

/// Liquid: pools with clear edges, lit from above, with a bright rim like wet glass.
private struct GlossStill: View {
    let colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                // The glow the pools cast.
                Canvas { ctx, size in draw(ctx, size, rim: false) }
                    .blur(radius: width * 0.12)
                    .opacity(0.8)
                Canvas { ctx, size in draw(ctx, size, rim: true) }
                    .blur(radius: width * 0.006)
                    .opacity(0.75)
            }
            .drawingGroup()
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, rim: Bool) {
        let w = size.width, h = size.height
        // Centre (fractions of the size), radius (fraction of the width), turn, colour.
        let pools: [(CGFloat, CGFloat, CGFloat, Double, Int)] = [
            (0.92, 0.1, 0.46, 0.4, 0), (0.02, 0.38, 0.4, 2.1, 1), (0.86, 0.66, 0.36, 3.9, 2),
            (0.2, 0.94, 0.52, 5.2, 0),
        ]
        for (x, y, r, turn, color) in pools {
            let centre = CGPoint(x: w * x, y: h * y), radius = w * r
            // A circle pushed out of round by two waves.
            var path = Path()
            for step in 0...72 {
                let a = Double(step) / 72 * 2 * .pi
                let k = 1 + 0.16 * sin(a * 2 + turn) + 0.08 * sin(a * 3 - turn * 1.7)
                let point = CGPoint(x: centre.x + cos(a) * radius * k, y: centre.y + sin(a) * radius * k)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            let tint = colors[color % colors.count]
            ctx.fill(path, with: .linearGradient(
                Gradient(colors: [tint, tint.opacity(0.55), tint.opacity(0.15)]),
                startPoint: CGPoint(x: centre.x - radius, y: centre.y - radius),
                endPoint: CGPoint(x: centre.x + radius, y: centre.y + radius)))
            guard rim else { continue }
            ctx.stroke(path, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.65), .white.opacity(0), .white.opacity(0.2)]),
                startPoint: CGPoint(x: centre.x - radius, y: centre.y - radius),
                endPoint: CGPoint(x: centre.x + radius, y: centre.y + radius)), lineWidth: max(1, w * 0.005))
        }
    }
}

/// A deep two-tone fall with one glow high on the right.
private struct DeepGradient: View {
    let base: Color
    let mid: Color
    let glow: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [mid, base, base, mid.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [glow.opacity(0.55), .clear], center: UnitPoint(x: 0.88, y: 0.1),
                               startRadius: 0, endRadius: proxy.size.width * 1.1)
                RadialGradient(colors: [glow.opacity(0.28), .clear], center: UnitPoint(x: 0.05, y: 0.82),
                               startRadius: 0, endRadius: proxy.size.width * 0.9)
            }
        }
    }
}

/// The same "random" numbers every time, so a pattern doesn't change between two drawings.
private struct Scatter {
    var state: UInt64

    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 33) / Double(1 << 31)
    }
}

private struct StarStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for (x, y, color) in [(0.8, 0.18, 0), (0.15, 0.7, 1)] {
                let centre = CGPoint(x: w * x, y: h * y)
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(colors: [colors[color % colors.count].opacity(0.75), .clear]), center: centre, startRadius: 0, endRadius: w * 0.9))
            }
            var random = Scatter(state: 7)
            let count = min(260, Int(w * h / 1_300))
            for i in 0..<count {
                let point = CGPoint(x: random.next() * w, y: random.next() * h)
                let radius = 0.4 + pow(random.next(), 3) * 1.5
                let alpha = 0.25 + random.next() * 0.65
                ctx.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(.white.opacity(alpha)))
                // A few bright ones carry a halo.
                if i % 37 == 0 {
                    ctx.fill(Path(ellipseIn: CGRect(x: point.x - 7, y: point.y - 7, width: 14, height: 14)),
                             with: .radialGradient(Gradient(colors: [.white.opacity(0.35), .clear]), center: point, startRadius: 0, endRadius: 7))
                }
            }
        }
        .drawingGroup()
    }
}

private struct WaveStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for band in 0..<6 {
                let base = h * (0.3 + 0.13 * Double(band))
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for step in 0...60 {
                    let x = w * Double(step) / 60
                    let y = base + sin(Double(step) / 60 * 2 * .pi * 1.2 + Double(band) * 1.4) * h * 0.04
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                let tint = colors[band % colors.count]
                ctx.fill(path, with: .linearGradient(Gradient(colors: [tint.opacity(0.42), tint.opacity(0.05)]),
                    startPoint: CGPoint(x: 0, y: base - h * 0.04), endPoint: CGPoint(x: 0, y: base + h * 0.3)))
                ctx.stroke(path, with: .color(.white.opacity(0.12)), lineWidth: 0.8)
            }
        }
        .drawingGroup()
    }
}

private struct GrainStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [colors[0], .clear, colors[1].opacity(0.7)]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            var random = Scatter(state: 11)
            // Two paths, one fill each: thousands of separate fills would be slow to draw.
            var light = Path(), shade = Path()
            for i in 0..<min(9_000, Int(w * h / 36)) {
                let rect = CGRect(x: random.next() * w, y: random.next() * h, width: 1.1, height: 1.1)
                if i.isMultiple(of: 2) { light.addRect(rect) } else { shade.addRect(rect) }
            }
            ctx.fill(light, with: .color(.white.opacity(0.16)))
            ctx.fill(shade, with: .color(.black.opacity(0.35)))
        }
        .drawingGroup()
    }
}

/// A soft light of one colour, filling the canvas from `centre`.
private func glow(_ ctx: GraphicsContext, _ size: CGSize, _ color: Color, at centre: UnitPoint, reach: CGFloat) {
    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
        Gradient(colors: [color, .clear]), center: CGPoint(x: size.width * centre.x, y: size.height * centre.y),
        startRadius: 0, endRadius: size.width * reach))
}

private func circle(_ centre: CGPoint, _ radius: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
}

/// Out-of-focus lights: discs of different sizes, the far ones softer.
private struct BokehStill: View {
    let colors: [Color]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                discs(seed: 3, count: 14, radius: 0.07...0.2, alpha: 0.4)
                    .blur(radius: proxy.size.width * 0.035)
                discs(seed: 19, count: 22, radius: 0.02...0.08, alpha: 0.38)
                    .blur(radius: proxy.size.width * 0.005)
            }
            .drawingGroup()
        }
    }

    private func discs(seed: UInt64, count: Int, radius: ClosedRange<Double>, alpha: Double) -> some View {
        Canvas { ctx, size in
            var random = Scatter(state: seed)
            for i in 0..<count {
                let centre = CGPoint(x: random.next() * size.width, y: random.next() * size.height)
                let r = size.width * (radius.lowerBound + random.next() * (radius.upperBound - radius.lowerBound))
                let tint = colors[i % colors.count]
                let disc = circle(centre, r)
                ctx.fill(disc, with: .color(tint.opacity(alpha * (0.4 + random.next() * 0.6))))
                ctx.stroke(disc, with: .color(tint.opacity(alpha)), lineWidth: 1)
            }
        }
    }
}

/// Map contours: rings around two hills, pushed out of round.
private struct ContourStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            glow(ctx, size, colors[0].opacity(0.22), at: UnitPoint(x: 0.85, y: 0.2), reach: 0.9)
            glow(ctx, size, colors[1].opacity(0.18), at: UnitPoint(x: 0.1, y: 0.8), reach: 0.9)
            for (hill, centre) in [CGPoint(x: w * 0.88, y: h * 0.18), CGPoint(x: w * 0.08, y: h * 0.78)].enumerated() {
                for ring in 1...16 {
                    let radius = w * 0.07 * Double(ring)
                    var path = Path()
                    for step in 0...90 {
                        let a = Double(step) / 90 * 2 * .pi
                        let k = 1 + 0.14 * sin(a * 3 + Double(ring) * 0.35 + Double(hill) * 2) + 0.06 * sin(a * 5 - Double(ring) * 0.5)
                        let point = CGPoint(x: centre.x + cos(a) * radius * k, y: centre.y + sin(a) * radius * k)
                        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    path.closeSubpath()
                    ctx.stroke(path, with: .color(colors[hill % colors.count].opacity(max(0.05, 0.4 - Double(ring) * 0.02))), lineWidth: 1)
                }
            }
        }
        .drawingGroup()
    }
}

/// A striped sun on the horizon and a grid running up to it. Kept low and dim under the text.
private struct RetroGridStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let horizon = h * 0.64
            glow(ctx, size, colors[2].opacity(0.3), at: UnitPoint(x: 0.5, y: 0.64), reach: 1)
            var sun = ctx
            // The upper half only, cut by gaps that widen toward the horizon.
            var bands = Path()
            let radius = w * 0.34
            var y = horizon - radius
            var gap = 1.0
            while y < horizon {
                let height = max(3, radius * 0.13 - gap)
                bands.addRect(CGRect(x: 0, y: y, width: w, height: height))
                y += height + gap
                gap += 1.1
            }
            sun.clip(to: bands)
            sun.fill(circle(CGPoint(x: w / 2, y: horizon), radius), with: .linearGradient(
                Gradient(colors: [colors[0].opacity(0.45), colors[1].opacity(0.35)]),
                startPoint: CGPoint(x: 0, y: horizon - radius), endPoint: CGPoint(x: 0, y: horizon)))
            ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .color(Color.black.opacity(0.45)))
            var grid = Path()
            for i in -9...9 {
                grid.move(to: CGPoint(x: w / 2 + Double(i) * w * 0.035, y: horizon))
                grid.addLine(to: CGPoint(x: w / 2 + Double(i) * w * 0.28, y: h))
            }
            for i in 0...10 {
                let line = horizon + (h - horizon) * pow(Double(i) / 10, 2)
                grid.move(to: CGPoint(x: 0, y: line))
                grid.addLine(to: CGPoint(x: w, y: line))
            }
            ctx.stroke(grid, with: .color(colors[1].opacity(0.5)), lineWidth: 1)
        }
        .drawingGroup()
    }
}

/// A record's grooves, centred off the corner, with two bands of reflected light.
private struct VinylStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let centre = CGPoint(x: w * 0.95, y: h * 0.24)
            glow(ctx, size, colors[0].opacity(0.3), at: UnitPoint(x: 0.95, y: 0.24), reach: 1)
            glow(ctx, size, colors[1].opacity(0.2), at: UnitPoint(x: 0.1, y: 0.85), reach: 0.9)
            var radius = w * 0.12
            var i = 0
            while radius < max(w, h) * 1.15 {
                let strong = i % 6 == 0
                ctx.stroke(circle(centre, radius), with: .color(.white.opacity(strong ? 0.16 : 0.06)), lineWidth: strong ? 1.4 : 0.8)
                radius += max(4, w * 0.022)
                i += 1
            }
            ctx.fill(circle(centre, w * 0.1), with: .color(colors[0].opacity(0.55)))
        }
        .drawingGroup()
    }
}

private struct ConstellationStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            glow(ctx, size, colors[1].opacity(0.4), at: UnitPoint(x: 0.2, y: 0.15), reach: 1)
            glow(ctx, size, colors[0].opacity(0.14), at: UnitPoint(x: 0.9, y: 0.75), reach: 0.9)
            var random = Scatter(state: 23)
            // One star in each cell of a loose grid, so none bunch up.
            let columns = 5, rows = max(1, Int(h / (w / Double(columns))))
            var stars: [CGPoint] = []
            for row in 0..<rows {
                for column in 0..<columns {
                    stars.append(CGPoint(x: (Double(column) + random.next()) * w / Double(columns),
                                         y: (Double(row) + random.next()) * h / Double(rows)))
                }
            }
            let reach = w / Double(columns) * 1.25
            var lines = Path()
            for (i, a) in stars.enumerated() {
                for b in stars[(i + 1)...] where hypot(a.x - b.x, a.y - b.y) < reach {
                    lines.move(to: a)
                    lines.addLine(to: b)
                }
            }
            ctx.stroke(lines, with: .color(colors[0].opacity(0.17)), lineWidth: 0.8)
            for star in stars {
                let r = 0.8 + random.next() * 1.6
                ctx.fill(circle(star, r * 3.5), with: .radialGradient(Gradient(colors: [colors[0].opacity(0.45), .clear]),
                                                                   center: star, startRadius: 0, endRadius: r * 3.5))
                ctx.fill(circle(star, r), with: .color(.white.opacity(0.85)))
            }
        }
        .drawingGroup()
    }
}

private struct SakuraStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            glow(ctx, size, colors[2].opacity(0.75), at: UnitPoint(x: 0.85, y: 0.1), reach: 1.1)
            glow(ctx, size, colors[1].opacity(0.2), at: UnitPoint(x: 0.1, y: 0.9), reach: 0.8)
            var random = Scatter(state: 41)
            for i in 0..<34 {
                let at = CGPoint(x: random.next() * w, y: random.next() * h)
                let length = w * (0.025 + random.next() * 0.045)
                // A petal: two curves from the stem to a notched tip.
                var petal = Path()
                petal.move(to: CGPoint(x: 0, y: length))
                petal.addCurve(to: CGPoint(x: -length * 0.2, y: -length), control1: CGPoint(x: -length, y: length * 0.4),
                               control2: CGPoint(x: -length * 0.8, y: -length * 0.8))
                petal.addLine(to: CGPoint(x: 0, y: -length * 0.7))
                petal.addLine(to: CGPoint(x: length * 0.2, y: -length))
                petal.addCurve(to: CGPoint(x: 0, y: length), control1: CGPoint(x: length * 0.8, y: -length * 0.8),
                               control2: CGPoint(x: length, y: length * 0.4))
                var turned = ctx
                turned.translateBy(x: at.x, y: at.y)
                turned.rotate(by: .radians(random.next() * 2 * .pi))
                turned.fill(petal, with: .color(colors[i % 2].opacity(0.22 + random.next() * 0.45)))
            }
        }
        .drawingGroup()
    }
}

private struct HoneycombStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            glow(ctx, size, colors[1].opacity(0.6), at: UnitPoint(x: 0.85, y: 0.15), reach: 1.1)
            let radius = w / 11
            let step = radius * 3.0.squareRoot()
            var random = Scatter(state: 5)
            var row = 0
            var y = 0.0
            while y < h + radius {
                var x = row.isMultiple(of: 2) ? 0 : step / 2
                while x < w + radius {
                    var cell = Path()
                    for corner in 0..<6 {
                        let a = Double(corner) / 6 * 2 * .pi + .pi / 6
                        let point = CGPoint(x: x + cos(a) * (radius - 2), y: y + sin(a) * (radius - 2))
                        if corner == 0 { cell.move(to: point) } else { cell.addLine(to: point) }
                    }
                    cell.closeSubpath()
                    // A few cells are filled, as if lit.
                    if random.next() > 0.9 { ctx.fill(cell, with: .color(colors[0].opacity(0.16))) }
                    ctx.stroke(cell, with: .color(colors[0].opacity(0.17)), lineWidth: 1)
                    x += step
                }
                y += radius * 1.5
                row += 1
            }
        }
        .drawingGroup()
    }
}

private struct RainStill: View {
    let colors: [Color]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            glow(ctx, size, colors[1].opacity(0.9), at: UnitPoint(x: 0.3, y: 0.1), reach: 1.2)
            var random = Scatter(state: 31)
            for _ in 0..<min(150, Int(w * h / 2_200)) {
                let top = CGPoint(x: random.next() * w * 1.2, y: random.next() * h)
                let length = h * (0.02 + random.next() * 0.07)
                let end = CGPoint(x: top.x - length * 0.22, y: top.y + length)
                var streak = Path()
                streak.move(to: top)
                streak.addLine(to: end)
                ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, colors[0].opacity(0.25 + random.next() * 0.45)]),
                                                         startPoint: top, endPoint: end),
                           style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
        }
        .drawingGroup()
    }
}
