import SwiftUI
import UIKit

// Font Studio and Lyrics Style Studio: the stored choices and how they turn into type.
// Presentation only, like the rest of the appearance store. Stored values are strings, so a file
// made by a newer build still opens here (unknown values fall back), and the same JSON travels to
// Android and the website's Playground.

// MARK: - Fonts

/// The type families every font slot offers. All are built into iOS: nothing is downloaded.
enum FontFamily: String, CaseIterable, Identifiable, Sendable, Codable {
    case modern, minimal, rounded, editorial, serif, futuristic, mono
    /// Bundled with the app (SIL Open Font License; Resources/Fonts).
    case inter, roboto, googleSans, jakarta

    var id: String { rawValue }

    init(stored raw: String?) { self = raw.flatMap(FontFamily.init(rawValue:)) ?? .inter }

    var title: String {
        switch self {
        case .modern: "Modern"
        case .minimal: "Minimal"
        case .rounded: "Rounded"
        case .editorial: "Editorial"
        case .serif: "Serif"
        case .futuristic: "Futuristic"
        case .mono: "Mono"
        case .inter: "Inter"
        case .roboto: "Roboto"
        case .googleSans: "Google Sans"
        case .jakarta: "Jakarta"
        }
    }

    /// The face behind the name, as the studio shows it.
    var faceName: String {
        switch self {
        case .modern: "SF Pro"
        case .minimal: "Avenir Next"
        case .rounded: "SF Rounded"
        case .editorial: "Didot"
        case .serif: "New York"
        case .futuristic: "Futura"
        case .mono: "SF Mono"
        case .inter: "Inter"
        case .roboto: "Roboto"
        case .googleSans: "Google Sans"
        case .jakarta: "Plus Jakarta Sans"
        }
    }

    /// The named family, for the faces that aren't a design of the system font.
    private var familyName: String? {
        switch self {
        case .minimal: "Avenir Next"
        case .editorial: "Didot"
        case .futuristic: "Futura"
        default: nil
        }
    }

    private var systemDesign: UIFontDescriptor.SystemDesign {
        switch self {
        case .rounded: .rounded
        case .serif: .serif
        case .mono: .monospaced
        default: .default
        }
    }

    /// The PostScript name of a variable bundled family's file (its weight is an axis).
    var variableName: String? {
        switch self {
        case .roboto: "Roboto-Regular"
        case .googleSans: "GoogleSans-Regular"
        case .jakarta: "PlusJakartaSans-Regular"
        default: nil
        }
    }

    /// The weights the variable file covers.
    var weightRange: ClosedRange<CGFloat> {
        switch self {
        case .googleSans: 400...700
        case .jakarta: 200...800
        default: 100...900
        }
    }

    /// Inter's static file for a weight (the 100…900 scale).
    static func interName(axis: CGFloat) -> String {
        switch axis {
        case 800...: "Inter24pt-ExtraBold"
        case 650..<800: "Inter24pt-Bold"
        case 550..<650: "Inter24pt-SemiBold"
        case 450..<550: "Inter24pt-Medium"
        default: "Inter24pt-Regular"
        }
    }

    /// UIKit's weight on the 100…900 scale a variable font's axis uses.
    static func axis(_ weight: UIFont.Weight) -> CGFloat {
        let w = weight.rawValue
        switch w {
        case ..<(-0.7): return 100
        case ..<(-0.5): return 200
        case ..<(-0.2): return 300
        case ..<0.1: return 400
        case ..<0.27: return 500
        case ..<0.35: return 600
        case ..<0.48: return 700
        case ..<0.6: return 800
        default: return 900
        }
    }

    /// A bundled family at a size and weight (the weight set on the variable axis, within what the file has).
    private func bundledUIFont(size: CGFloat, weight: UIFont.Weight) -> UIFont? {
        let value = Self.axis(weight)
        if self == .inter { return UIFont(name: Self.interName(axis: value), size: size) }
        guard let name = variableName else { return nil }
        let clamped = min(max(value, weightRange.lowerBound), weightRange.upperBound)
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: name,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [NSNumber(value: 2003265652): clamped], // 'wght'
        ])
        return UIFont(descriptor: descriptor, size: size)
    }

    /// The face at a size and weight. A named family takes the nearest weight it has.
    func uiFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        if let bundled = bundledUIFont(size: size, weight: weight) { return bundled }
        if let familyName {
            let descriptor = UIFontDescriptor(fontAttributes: [
                .family: familyName,
                .traits: [UIFontDescriptor.TraitKey.weight: weight],
            ])
            return UIFont(descriptor: descriptor, size: size)
        }
        let system = UIFont.systemFont(ofSize: size, weight: weight)
        guard self != .modern, let designed = system.fontDescriptor.withDesign(systemDesign) else { return system }
        return UIFont(descriptor: designed, size: size)
    }

    func font(size: CGFloat, weight: FontWeightChoice) -> Font {
        Font(uiFont(size: size, weight: weight.uiWeight))
    }

    /// What the whole interface takes from the family. SwiftUI applies a design or a width to every
    /// system font that doesn't name its own, so the app's hierarchy (sizes, weights) is kept.
    var interfaceDesign: Font.Design? {
        switch self {
        case .rounded: .rounded
        case .editorial, .serif: .serif
        case .mono: .monospaced
        default: nil
        }
    }

    var interfaceWidth: Font.Width? {
        switch self {
        case .minimal: .condensed
        case .futuristic: .expanded
        default: nil
        }
    }
}

enum FontWeightChoice: String, CaseIterable, Identifiable, Sendable, Codable {
    case light, regular, medium, semibold, bold, heavy

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var uiWeight: UIFont.Weight {
        switch self {
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        }
    }
}

/// Font Studio's three slots: the interface, song titles and lyrics (lyrics live in LyricsOptions,
/// so a lyrics style can carry its own face).
struct FontOptions: Codable, Hashable, Sendable {
    var ui: FontFamily = .inter
    /// The interface's text size, as a step against the system's Dynamic Type (-2…+2).
    var uiSize: Int = 0
    var titles: FontFamily = .inter
    var titleScale: Double = 1
    var titleWeight: FontWeightChoice = .bold

    static let uiSizeRange = -2...2

    /// Whether the titles differ from the app's own, so an untouched studio changes nothing.
    var titlesCustomised: Bool { titles != .inter || titleScale != 1 || titleWeight != .bold }

    /// A song title's font: the place's own (`fallback`) until the person sets a title face.
    func titleFont(size: CGFloat, typeSize: DynamicTypeSize, fallback: Font) -> Font {
        guard titlesCustomised else { return fallback }
        return titles.font(size: TypeScale.scaled(size * CGFloat(titleScale), for: typeSize), weight: titleWeight)
    }
    static let titleScaleRange: ClosedRange<Double> = 0.8...1.3

    func sanitised() -> FontOptions {
        var o = self
        o.uiSize = min(max(o.uiSize, Self.uiSizeRange.lowerBound), Self.uiSizeRange.upperBound)
        o.titleScale = min(max(o.titleScale, Self.titleScaleRange.lowerBound), Self.titleScaleRange.upperBound)
        return o
    }

    // Unknown values from a newer build fall back one field at a time.
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ui = FontFamily(stored: try? c.decode(String.self, forKey: .ui))
        uiSize = (try? c.decode(Int.self, forKey: .uiSize)) ?? 0
        titles = FontFamily(stored: try? c.decode(String.self, forKey: .titles))
        titleScale = (try? c.decode(Double.self, forKey: .titleScale)) ?? 1
        titleWeight = (try? c.decode(String.self, forKey: .titleWeight)).flatMap(FontWeightChoice.init(rawValue:)) ?? .bold
    }

    /// How much bigger or smaller a fixed-size system face is drawn than with Font Studio's text size at its default.
    @MainActor var systemFaceScale: CGFloat {
        let system = DynamicTypeSize(UIApplication.shared.preferredContentSizeCategory) ?? .large
        var untouched = self
        untouched.uiSize = 0
        return TypeScale.factor(typeSize(from: system)) / TypeScale.factor(untouched.typeSize(from: system))
    }

    /// The app's own size sits one step under the system's, which matches the Android app's type
    /// (22 headings, 16 titles, 14 subtitles).
    static let baseStep = -1

    /// The Dynamic Type size the interface is drawn at: the system's, moved by the app's own step
    /// and `uiSize`, and kept out of the accessibility sizes unless the system is already there.
    func typeSize(from system: DynamicTypeSize) -> DynamicTypeSize {
        // A reader on an accessibility size keeps it unless they ask for another here.
        let step = uiSize + (system.isAccessibilitySize ? 0 : Self.baseStep)
        guard step != 0 else { return system }
        let all = DynamicTypeSize.allCases
        guard let at = all.firstIndex(of: system) else { return system }
        let ceiling = max(all.firstIndex(of: .xxxLarge) ?? at, at)
        return all[min(max(at + step, 0), ceiling)]
    }
}

// MARK: - Lyrics

/// The seven lyrics layouts. Each sets every option below; the person can tune any of them after.
enum LyricsLayout: String, CaseIterable, Identifiable, Sendable, Codable {
    case appleMusic, cinematic, minimal, karaoke, floatingGlass, typography, immersive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleMusic: "Classic Sync"
        case .cinematic: "Cinematic"
        case .minimal: "Minimal"
        case .karaoke: "Karaoke"
        case .floatingGlass: "Floating Glass"
        case .typography: "Typography"
        case .immersive: "Immersive"
        }
    }

    var summary: String {
        switch self {
        case .appleMusic: "Big bold lines, the sung one lit and the rest softly blurred."
        case .cinematic: "Centred serif lines between letterbox bands, fading like subtitles."
        case .minimal: "Small, light and quiet: no glow, no blur, just the words."
        case .karaoke: "Centred and rounded, each word filling in your accent as it is sung."
        case .floatingGlass: "The sung line rides on a pane of Liquid Glass."
        case .typography: "Editorial type set large and tight, like a poster."
        case .immersive: "Huge centred lines on black; only the lines around the singing show."
        }
    }

    var symbol: String {
        switch self {
        case .appleMusic: "quote.bubble"
        case .cinematic: "film"
        case .minimal: "text.alignleft"
        case .karaoke: "music.mic"
        case .floatingGlass: "rectangle.on.rectangle"
        case .typography: "textformat.size.larger"
        case .immersive: "arrow.up.left.and.arrow.down.right"
        }
    }

    /// Every option as the layout was designed.
    var preset: LyricsOptions {
        var o = LyricsOptions()
        o.layout = self
        switch self {
        case .appleMusic: break
        case .cinematic:
            o.font = .serif; o.weight = .semibold; o.scale = 0.9; o.align = .centre
            o.highlight = .bright; o.spacing = .airy; o.backdrop = .letterbox; o.transition = .fade
        case .minimal:
            o.font = .minimal; o.weight = .medium; o.scale = 0.72; o.highlight = .bright
            o.spacing = .compact; o.backdrop = .artwork; o.transition = .still
        case .karaoke:
            o.font = .rounded; o.weight = .heavy; o.scale = 0.95; o.align = .centre
            o.highlight = .accent; o.spacing = .standard; o.backdrop = .dim; o.transition = .scale
        case .floatingGlass:
            o.font = .modern; o.weight = .bold; o.scale = 0.85; o.highlight = .glow
            o.spacing = .airy; o.backdrop = .glass; o.transition = .smooth
        case .typography:
            o.font = .editorial; o.weight = .bold; o.scale = 1.2; o.highlight = .bright
            o.spacing = .compact; o.backdrop = .artwork; o.transition = .smooth
        case .immersive:
            o.font = .modern; o.weight = .heavy; o.scale = 1.25; o.align = .centre
            o.highlight = .glow; o.spacing = .airy; o.backdrop = .solid; o.transition = .scale
        }
        return o
    }
}

enum LyricsAlign: String, CaseIterable, Identifiable, Sendable, Codable {
    case leading, centre, trailing
    var id: String { rawValue }
    var title: String { switch self { case .leading: "Left"; case .centre: "Centre"; case .trailing: "Right" } }
    var symbol: String { switch self { case .leading: "text.alignleft"; case .centre: "text.aligncenter"; case .trailing: "text.alignright" } }
}

enum LyricsHighlight: String, CaseIterable, Identifiable, Sendable, Codable {
    case glow, accent, bright
    var id: String { rawValue }
    var title: String { switch self { case .glow: "Glow"; case .accent: "Accent colour"; case .bright: "Bright only" } }
}

enum LyricsSpacing: String, CaseIterable, Identifiable, Sendable, Codable {
    case compact, standard, airy
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    /// The line height against the face's own.
    var lineFactor: CGFloat { switch self { case .compact: 0.9; case .standard: 1; case .airy: 1.08 } }
    /// The extra room between lines.
    var gap: CGFloat { switch self { case .compact: 0; case .standard: 0; case .airy: 14 } }
}

enum LyricsBackdrop: String, CaseIterable, Identifiable, Sendable, Codable {
    case artwork, dim, glass, letterbox, solid
    var id: String { rawValue }
    var title: String {
        switch self {
        case .artwork: "Artwork"
        case .dim: "Dimmed"
        case .glass: "Glass pane"
        case .letterbox: "Letterbox"
        case .solid: "Black"
        }
    }
}

enum LyricsTransition: String, CaseIterable, Identifiable, Sendable, Codable {
    case smooth, fade, scale, still
    var id: String { rawValue }
    var title: String {
        switch self {
        case .smooth: "Smooth scroll"
        case .fade: "Fade"
        case .scale: "Zoom"
        case .still: "Still"
        }
    }
}

/// Lyrics Style Studio. The timing and the follow are the same in every layout: only how the
/// words look and how a line hands over changes.
struct LyricsOptions: Codable, Hashable, Sendable {
    var layout: LyricsLayout = .appleMusic
    var font: FontFamily = .inter
    var weight: FontWeightChoice = .heavy
    /// Against the layout's own size (34 pt for a synced line).
    var scale: Double = 1
    var align: LyricsAlign = .leading
    var highlight: LyricsHighlight = .glow
    var spacing: LyricsSpacing = .standard
    var backdrop: LyricsBackdrop = .artwork
    var transition: LyricsTransition = .smooth

    static let scaleRange: ClosedRange<Double> = 0.65...1.35

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: RawRepresentable>(_ key: CodingKeys, _ fallback: T) -> T where T.RawValue == String {
            (try? c.decode(String.self, forKey: key)).flatMap(T.init(rawValue:)) ?? fallback
        }
        layout = value(.layout, .appleMusic)
        font = value(.font, .inter)
        weight = value(.weight, .heavy)
        scale = (try? c.decode(Double.self, forKey: .scale)) ?? 1
        align = value(.align, .leading)
        highlight = value(.highlight, .glow)
        spacing = value(.spacing, .standard)
        backdrop = value(.backdrop, .artwork)
        transition = value(.transition, .smooth)
    }

    func sanitised() -> LyricsOptions {
        var o = self
        o.scale = min(max(o.scale, Self.scaleRange.lowerBound), Self.scaleRange.upperBound)
        return o
    }

    /// Whether the options are still the layout's own, untouched.
    var isPreset: Bool { self == layout.preset }

    /// The lead line's face for one of the panel's typefaces, at the reader's size already scaled.
    func applied(to typeface: LyricTypeface, lead: Bool) -> LyricTypeface {
        var t = typeface
        let factor = CGFloat(scale)
        // At 1× the panel's own metrics stand exactly: the default look is today's look.
        if factor != 1 { t.size = (typeface.size * factor).rounded() }
        if factor * spacing.lineFactor != 1 { t.lineHeight = (typeface.lineHeight * factor * spacing.lineFactor).rounded() }
        t.family = font
        if lead { t.weight = weight.uiWeight }
        t.centred = align == .centre
        return t
    }

    /// How far the lines either side of the sung one fade, by layout.
    var dimFalloff: Double {
        switch layout {
        case .immersive: 0.35
        case .minimal: 0.75
        default: 1
        }
    }
}

extension EnvironmentValues {
    @Entry var lyricsOptions = LyricsOptions()
    @Entry var fontOptions = FontOptions()
}

extension View {
    /// Keeps a song title's own face when Font Studio sets one: the interface face (a design or a
    /// width over the whole app) would otherwise replace it.
    @ViewBuilder
    func keepsTitleFace(_ fonts: FontOptions) -> some View {
        if fonts.titlesCustomised { self.fontDesign(nil).fontWidth(nil) } else { self }
    }

    /// A song title in Font Studio's title face. `size` is the place's own size before the scale.
    func songTitleFont(_ size: CGFloat, weight: FontWeightChoice? = nil) -> some View {
        modifier(SongTitleFont(size: size, weight: weight))
    }
}

private struct SongTitleFont: ViewModifier {
    @Environment(\.fontOptions) private var fonts
    @Environment(\.dynamicTypeSize) private var typeSize
    let size: CGFloat
    let weight: FontWeightChoice?

    func body(content: Content) -> some View {
        let scaled = TypeScale.scaled(size * CGFloat(fonts.titleScale), for: typeSize)
        content.font(fonts.titles.font(size: scaled, weight: weight ?? fonts.titleWeight)).fontDesign(nil).fontWidth(nil)
    }
}
