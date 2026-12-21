import Foundation
import Theming

/// How the player's artwork backdrop is toned (Adaptive artwork backgrounds). Pure: decided from
/// the mesh's own control colours. The artwork itself is never filtered — only the wash behind it.
///
/// Low-chroma warm washes (beige, tan, brown) and greys read as mud once blurred over a whole
/// screen. Those are calmed toward a neutral charcoal and lit by a cool secondary glow; washes that
/// already carry colour get a light lift; the rest is left alone.
nonisolated struct BackdropTone: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case muddy, vivid, neutral }

    let kind: Kind
    /// Mean chroma (max − min channel) of the colours, weighted by their brightness: unlike HSB
    /// saturation, a dark brown scores low, as it looks.
    let saturation: Double
    /// Weighted mean hue in degrees, 0…360.
    let hue: Double

    init(colors: [ThemeColor]) {
        var weight = 0.0, sat = 0.0, x = 0.0, y = 0.0
        for c in colors {
            let (h, s, v) = Self.hsb(c)
            let w = max(v, 0.05)
            weight += w
            let chroma = s * v
            sat += chroma * w
            x += cos(h * .pi / 180) * chroma * w
            y += sin(h * .pi / 180) * chroma * w
        }
        saturation = weight > 0 ? sat / weight : 0
        var meanHue = atan2(y, x) * 180 / .pi
        if meanHue < 0 { meanHue += 360 }
        hue = meanHue
        let warm = (15...65).contains(hue)
        if saturation < 0.08 || (warm && saturation < 0.3) {
            kind = .muddy
        } else if saturation > 0.4 {
            kind = .vivid
        } else {
            kind = .neutral
        }
    }

    /// No toning at all (the setting is off, or there is no mesh yet).
    var neutralised: BackdropTone { BackdropTone(kind: .neutral, saturation: saturation, hue: hue) }

    private init(kind: Kind, saturation: Double, hue: Double) {
        self.kind = kind
        self.saturation = saturation
        self.hue = hue
    }

    /// The saturation multiplier for the wash.
    var saturationScale: Double {
        switch kind {
        case .muddy: 0.45
        case .vivid: 1.12
        case .neutral: 1.0
        }
    }

    /// How strongly the cool secondary glow shows (muddy washes only).
    var glow: Double { kind == .muddy ? 0.32 : 0 }

    static func hsb(_ c: ThemeColor) -> (h: Double, s: Double, v: Double) {
        let r = c.red, g = c.green, b = c.blue
        let maxV = max(r, g, b), minV = min(r, g, b), d = maxV - minV
        var h = 0.0
        if d > 0 {
            if maxV == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if maxV == g { h = 60 * ((b - r) / d + 2) }
            else { h = 60 * ((r - g) / d + 4) }
        }
        if h < 0 { h += 360 }
        return (h, maxV > 0 ? d / maxV : 0, maxV)
    }
}
