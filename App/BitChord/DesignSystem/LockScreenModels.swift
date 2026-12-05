import CoreGraphics
import CoreImage
import Foundation

// Lock Screen Studio: the look of the cover iOS shows on the lock screen, Control Center, CarPlay
// and the watch. iOS draws that screen itself; an app only hands it a cover picture (and, on
// iOS 26+, an optional looping clip). So every look here is a composed *picture*: the system still
// decides its size, its crop, its blur behind and its controls. Independent of the player layout.

enum LockScreenStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case originalArtwork, fullScreen, cinematic, pureOLED, vinyl, gradient, artworkAdaptive, minimal

    static let `default` = LockScreenStyle.originalArtwork
    var id: String { rawValue }

    init(stored: String) { self = LockScreenStyle(rawValue: stored) ?? .default }

    var title: String {
        switch self {
        case .originalArtwork: "Original Artwork"
        case .fullScreen: "Full Screen"
        case .cinematic: "Cinematic"
        case .pureOLED: "Pure OLED"
        case .vinyl: "Vinyl"
        case .gradient: "Gradient"
        case .artworkAdaptive: "Artwork Adaptive"
        case .minimal: "Minimal"
        }
    }

    var summary: String {
        switch self {
        case .originalArtwork: "The cover exactly as the release has it."
        case .fullScreen: "The cover edge to edge, fading at the foot into a blur of itself, for the full-screen lock screen."
        case .cinematic: "A widescreen band of the cover between black bars, with a soft vignette."
        case .pureOLED: "The cover floating on true black: the darkest look, kind to OLED screens."
        case .vinyl: "The cover as the label of a black record."
        case .gradient: "The cover on a gradient made from its own two strongest colours."
        case .artworkAdaptive: "The cover on a blurred wash of itself, so the edges match."
        case .minimal: "A small cover on a quiet, muted field of its colour."
        }
    }

    var symbol: String {
        switch self {
        case .originalArtwork: "photo"
        case .fullScreen: "rectangle.inset.filled"
        case .cinematic: "film"
        case .pureOLED: "circle.fill"
        case .vinyl: "record.circle"
        case .gradient: "circle.lefthalf.filled.righthalf.striped.horizontal"
        case .artworkAdaptive: "drop.halffull"
        case .minimal: "square.dashed"
        }
    }
}

struct LockScreenOptions: Codable, Hashable, Sendable {
    var style: LockScreenStyle = .default
    /// Animated covers (the track's Canvas clip, square or 3:4) on iOS 26+. Off: the still only.
    /// Held back in Low Power Mode and with Reduce Motion, whatever this says.
    var animated = true

    init(style: LockScreenStyle = .default, animated: Bool = true) {
        self.style = style
        self.animated = animated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        style = LockScreenStyle(stored: (try? c.decode(String.self, forKey: .style)) ?? "")
        animated = (try? c.decode(Bool.self, forKey: .animated)) ?? true
    }

    func sanitised() -> LockScreenOptions { self }

    /// Whether the still is composed at all, given the power state: Low Power Mode keeps the plain
    /// cover, so no rendering happens on a phone saving energy.
    func composes(lowPower: Bool) -> Bool { style != .originalArtwork && !lowPower }

    /// Whether animated covers may go to the system.
    func allowsAnimation(lowPower: Bool, reduceMotion: Bool) -> Bool { animated && !lowPower && !reduceMotion }
}

// MARK: - Composer

/// Draws a cover in a look. Pure CoreGraphics and CoreImage: thread-safe, run off the main thread
/// once per cover and look (the engine caches the result). Square output, the shape the system
/// asks for; it scales and crops it itself.
enum LockScreenArtworkComposer {
    /// The composed picture's side: sharp on the largest lock screen without being heavy.
    static let side = 1200

    static func compose(_ cover: CGImage, style: LockScreenStyle, side: Int = side) -> CGImage? {
        guard style != .originalArtwork else { return nil }
        let size = CGFloat(side)
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        let colours = dominantColours(of: cover)

        switch style {
        case .originalArtwork:
            return nil
        case .fullScreen:
            // The wash shows through where the cover fades, as in the player's full-bleed layout.
            if let wash = blurred(cover, radius: 30) { drawAspectFill(ctx, wash, in: rect) } else { fill(ctx, rect, colours.bottom) }
            ctx.saveGState()
            if let mask = fadeMask(from: 0.58, to: 0.98) { ctx.clip(to: rect, mask: mask) }
            drawAspectFill(ctx, cover, in: rect)
            ctx.restoreGState()
            // A soft shade at the foot, under the system's controls.
            let shade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                   colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0.28)] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(shade, start: CGPoint(x: 0, y: size * 0.5), end: CGPoint(x: 0, y: 0), options: [])
        case .cinematic:
            fill(ctx, rect, CGColor(gray: 0, alpha: 1))
            let band = size / 2.39 * 1.25
            let bandRect = CGRect(x: 0, y: (size - band) / 2, width: size, height: band)
            ctx.saveGState()
            ctx.clip(to: bandRect)
            drawAspectFill(ctx, cover, in: bandRect)
            ctx.restoreGState()
            vignette(ctx, rect, strength: 0.55)
        case .pureOLED:
            fill(ctx, rect, CGColor(gray: 0, alpha: 1))
            drawCard(ctx, cover, side: size * 0.72, centre: CGPoint(x: size / 2, y: size / 2), corner: size * 0.04, shadow: false)
        case .vinyl:
            fill(ctx, rect, CGColor(gray: 0.04, alpha: 1))
            drawRecord(ctx, cover, rect: rect.insetBy(dx: size * 0.06, dy: size * 0.06))
        case .gradient:
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [colours.top, colours.bottom] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
            drawCard(ctx, cover, side: size * 0.64, centre: CGPoint(x: size / 2, y: size / 2), corner: size * 0.035, shadow: true)
        case .artworkAdaptive:
            if let wash = blurred(cover, radius: 40) { drawAspectFill(ctx, wash, in: rect) } else { fill(ctx, rect, colours.average) }
            fill(ctx, rect, CGColor(gray: 0, alpha: 0.18))
            drawCard(ctx, cover, side: size * 0.8, centre: CGPoint(x: size / 2, y: size / 2), corner: size * 0.03, shadow: true)
        case .minimal:
            fill(ctx, rect, muted(colours.average))
            drawCard(ctx, cover, side: size * 0.5, centre: CGPoint(x: size / 2, y: size / 2), corner: size * 0.02, shadow: false)
        }
        return ctx.makeImage()
    }

    // MARK: Square

    /// `cover` as a `side`-pixel square, or nil when it already is a large square (sent as it is).
    /// Black bars (a video thumbnail's letterbox or pillarbox) are trimmed first, then the middle
    /// square is taken, so the picture fills the frame instead of floating between bars.
    static func squared(_ cover: CGImage, side: Int = side) -> CGImage? {
        let content = contentRect(of: cover)
        let full = CGRect(x: 0, y: 0, width: cover.width, height: cover.height)
        let edge = min(content.width, content.height)
        if content == full, cover.width == cover.height, cover.width >= 1000 { return nil }
        guard edge >= 16 else { return nil }
        let crop = CGRect(x: (content.midX - edge / 2).rounded(), y: (content.midY - edge / 2).rounded(), width: edge, height: edge)
        guard let cropped = cover.cropping(to: crop),
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: side, height: side))
        return ctx.makeImage()
    }

    /// The part of `image` inside any near-black bars along its edges, in the image's pixels (top
    /// row first). Read from a small grey copy; the whole image when there are no bars, or when
    /// the picture is dark all over (a dark cover isn't a letterbox).
    static func contentRect(of image: CGImage) -> CGRect {
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let w = 64, h = max(8, min(64, Int((64 * Double(image.height) / Double(max(image.width, 1))).rounded())))
        var grey = [UInt8](repeating: 0, count: w * h)
        guard let ctx = CGContext(data: &grey, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return full }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        // In memory the first row is the image's top.
        func rowDark(_ y: Int) -> Bool { (0..<w).allSatisfy { grey[y * w + $0] < 24 } }
        func columnDark(_ x: Int) -> Bool { (0..<h).allSatisfy { grey[$0 * w + x] < 24 } }
        var top = 0, bottom = h - 1, left = 0, right = w - 1
        while top < bottom, rowDark(top) { top += 1 }
        while bottom > top, rowDark(bottom) { bottom -= 1 }
        while left < right, columnDark(left) { left += 1 }
        while right > left, columnDark(right) { right -= 1 }
        // Nothing but bars, or bars eating most of the frame: not a letterbox, keep the whole image.
        guard bottom - top + 1 >= h / 3, right - left + 1 >= w / 3 else { return full }
        if top == 0, bottom == h - 1, left == 0, right == w - 1 { return full }
        let sx = Double(image.width) / Double(w), sy = Double(image.height) / Double(h)
        // One sample in from each found edge: the scaled copy blurs the boundary row.
        let inset = top > 0 || bottom < h - 1 ? 1 : 0, insetX = left > 0 || right < w - 1 ? 1 : 0
        let x0 = Double(min(left + insetX, right)) * sx, x1 = Double(max(right + 1 - insetX, left + 1)) * sx
        let y0 = Double(min(top + inset, bottom)) * sy, y1 = Double(max(bottom + 1 - inset, top + 1)) * sy
        return CGRect(x: x0.rounded(), y: y0.rounded(), width: (x1 - x0).rounded(), height: (y1 - y0).rounded())
    }

    // MARK: Colour

    struct Colours { var top: CGColor; var bottom: CGColor; var average: CGColor }

    /// The cover's average, and the averages of its top and bottom halves, from an 8×8 sample.
    static func dominantColours(of image: CGImage) -> Colours {
        let n = 8
        var pixels = [UInt8](repeating: 0, count: n * n * 4)
        let fallback = Colours(top: CGColor(gray: 0.2, alpha: 1), bottom: CGColor(gray: 0.05, alpha: 1), average: CGColor(gray: 0.15, alpha: 1))
        guard let ctx = CGContext(data: &pixels, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return fallback }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        func mean(rows: Range<Int>) -> CGColor {
            var r = 0.0, g = 0.0, b = 0.0
            for y in rows { for x in 0..<n { let i = (y * n + x) * 4; r += Double(pixels[i]); g += Double(pixels[i + 1]); b += Double(pixels[i + 2]) } }
            let count = Double(rows.count * n) * 255
            return CGColor(srgbRed: r / count, green: g / count, blue: b / count, alpha: 1)
        }
        // Bitmap rows run top to bottom in memory.
        return Colours(top: mean(rows: 0..<n / 2), bottom: mean(rows: n / 2..<n), average: mean(rows: 0..<n))
    }

    /// A quieter, darker version of a colour, for Minimal's field.
    static func muted(_ colour: CGColor) -> CGColor {
        let c = colour.components ?? [0.2, 0.2, 0.2, 1]
        let grey = (c[0] + c[1] + c[2]) / 3
        func mix(_ v: CGFloat) -> CGFloat { (v * 0.45 + grey * 0.55) * 0.55 }
        return CGColor(srgbRed: mix(c[0]), green: mix(c[1]), blue: mix(c[2]), alpha: 1)
    }

    // MARK: Drawing

    private static func fill(_ ctx: CGContext, _ rect: CGRect, _ colour: CGColor) {
        ctx.setFillColor(colour)
        ctx.fill(rect)
    }

    private static func drawAspectFill(_ ctx: CGContext, _ image: CGImage, in rect: CGRect) {
        let scale = max(rect.width / CGFloat(image.width), rect.height / CGFloat(image.height))
        let w = CGFloat(image.width) * scale, h = CGFloat(image.height) * scale
        ctx.draw(image, in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
    }

    private static func drawCard(_ ctx: CGContext, _ image: CGImage, side: CGFloat, centre: CGPoint, corner: CGFloat, shadow: Bool) {
        let rect = CGRect(x: centre.x - side / 2, y: centre.y - side / 2, width: side, height: side)
        let path = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        if shadow {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.03), blur: side * 0.08, color: CGColor(gray: 0, alpha: 0.5))
            ctx.addPath(path)
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            ctx.fillPath()
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        drawAspectFill(ctx, image, in: rect)
        ctx.restoreGState()
    }

    private static func drawRecord(_ ctx: CGContext, _ cover: CGImage, rect: CGRect) {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = rect.width / 2
        ctx.setFillColor(CGColor(gray: 0.07, alpha: 1))
        ctx.fillEllipse(in: rect)
        // Grooves: thin rings, alternately lighter.
        ctx.setLineWidth(max(1, radius * 0.004))
        var r = radius * 0.97
        var lighter = false
        while r > radius * 0.42 {
            ctx.setStrokeColor(CGColor(gray: lighter ? 0.16 : 0.1, alpha: 1))
            ctx.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            r -= radius * 0.018
            lighter.toggle()
        }
        // A sheen across the grooves.
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        let sheen = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [CGColor(gray: 1, alpha: 0), CGColor(gray: 1, alpha: 0.08), CGColor(gray: 1, alpha: 0)] as CFArray,
                               locations: [0.3, 0.5, 0.7])!
        ctx.drawLinearGradient(sheen, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
        ctx.restoreGState()
        // The label: the cover, round, with a spindle hole.
        let label = radius * 0.4
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: centre.x - label, y: centre.y - label, width: label * 2, height: label * 2))
        ctx.clip()
        drawAspectFill(ctx, cover, in: CGRect(x: centre.x - label, y: centre.y - label, width: label * 2, height: label * 2))
        ctx.restoreGState()
        let hole = radius * 0.025
        ctx.setFillColor(CGColor(gray: 0.04, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: centre.x - hole, y: centre.y - hole, width: hole * 2, height: hole * 2))
    }

    private static func vignette(_ ctx: CGContext, _ rect: CGRect, strength: CGFloat) {
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: strength)] as CFArray, locations: [0.55, 1])!
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        ctx.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: rect.width * 0.72, options: [.drawsAfterEndLocation])
    }

    /// A vertical mask: opaque above `from` (a fraction down from the top), clear below `to`.
    private static func fadeMask(from: CGFloat, to: CGFloat) -> CGImage? {
        let h = 256
        guard let ctx = CGContext(data: nil, width: 1, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(), colors: [CGColor(gray: 1, alpha: 1), CGColor(gray: 0, alpha: 1)] as CFArray,
                                  locations: [0, 1])!
        // Bitmap y runs up: the top of the picture is y = h.
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: CGFloat(h) * (1 - from)), end: CGPoint(x: 0, y: CGFloat(h) * (1 - to)),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return ctx.makeImage()
    }

    private static func blurred(_ image: CGImage, radius: Double) -> CGImage? {
        // Blurred from a small copy: the wash has no detail to lose, and it is far cheaper.
        let input = CIImage(cgImage: image)
        let scale = 240 / max(input.extent.width, 1)
        let small = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let output = small.clampedToExtent().applyingGaussianBlur(sigma: radius * scale * 2).cropped(to: small.extent)
        return CIContext(options: [.useSoftwareRenderer: false]).createCGImage(output, from: small.extent)
    }
}
