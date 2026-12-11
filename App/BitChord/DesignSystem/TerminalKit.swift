import BitChordCore
import SwiftUI

// The Terminal collection's shared vocabulary: Terminal Studio's options, the six looks and their
// colours, and the few pieces every terminal screen is built from. Everything here is still: no
// flicker, no moving scanlines, no blur.

// MARK: - Terminal Studio's options

enum TerminalPhosphor: String, CaseIterable, Identifiable, Codable, Sendable {
    case layout, green, amber, cyan, white, magenta, custom
    var id: String { rawValue }
    var title: String { self == .layout ? "Layout's own" : rawValue.capitalized }

    /// The screen and ink colours, or nil to keep each layout's own.
    func colours(custom: RGB) -> (screen: RGB, ink: RGB)? {
        switch self {
        case .layout: return nil
        case .green: return (RGB(hex: 0x020A04), RGB(hex: 0x3CFF7A))
        case .amber: return (RGB(hex: 0x140C00), RGB(hex: 0xFFB000))
        case .cyan: return (RGB(hex: 0x040B13), RGB(hex: 0x4DF3FF))
        case .white: return (RGB(hex: 0x101010), RGB(hex: 0xE4E4DC))
        case .magenta: return (RGB(hex: 0x12040F), RGB(hex: 0xFF8ADF))
        case .custom:
            // A colour too dark to read on a dark screen is lifted until it reads.
            var ink = custom
            while ink.luminance < 0.45 { ink = ink.mixed(RGB(hex: 0xFFFFFF), 0.15) }
            return (ink.scaled(0.05), ink)
        }
    }
}

enum TerminalContrast: String, CaseIterable, Identifiable, Codable, Sendable {
    case soft, standard, maximum
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    /// How far secondary text fades into the screen.
    var fade: Double {
        switch self {
        case .soft: 0.34
        case .standard: 0.22
        case .maximum: 0
        }
    }
}

enum TerminalDensity: String, CaseIterable, Identifiable, Codable, Sendable {
    case roomy, standard, dense
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var rowHeight: CGFloat {
        switch self {
        case .roomy: 54
        case .standard: 46
        case .dense: 36
        }
    }
    var rowsPerPage: Int {
        switch self {
        case .roomy: 4
        case .standard: 5
        case .dense: 7
        }
    }
}

enum TerminalBorder: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic, single, double, dashed, none
    var id: String { rawValue }
    var title: String { self == .automatic ? "Layout's own" : rawValue.capitalized }
}

enum TerminalArtwork: String, CaseIterable, Identifiable, Codable, Sendable {
    case hidden, small, large
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct TerminalOptions: Codable, Hashable, Sendable {
    var phosphor = TerminalPhosphor.layout
    var customHex = "#C6FF4D"
    var contrast = TerminalContrast.standard
    var density = TerminalDensity.standard
    var border = TerminalBorder.automatic
    var artwork = TerminalArtwork.small
    var scanlines = false
    /// The mini player and tab bar take a terminal Home layout's look.
    var matchesBars = true

    init() {}

    /// Each value read on its own, so one this build doesn't know never resets the others.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        phosphor = read(.phosphor, phosphor)
        customHex = read(.customHex, customHex)
        contrast = read(.contrast, contrast)
        density = read(.density, density)
        border = read(.border, border)
        artwork = read(.artwork, artwork)
        scanlines = read(.scanlines, scanlines)
        matchesBars = read(.matchesBars, matchesBars)
    }
}

extension RGB {
    func mixed(_ other: RGB, _ amount: Double) -> RGB {
        RGB(r: r + (other.r - r) * amount, g: g + (other.g - g) * amount, b: b + (other.b - b) * amount)
    }
}

// MARK: - Looks

/// The six terminal looks. A layout, player, Library or mini player each draws in one of them.
enum TerminalLook: Sendable {
    case matrix, amber, cyber, unix, retro, dos

    var colours: (screen: RGB, ink: RGB, accent: RGB) {
        switch self {
        case .matrix: (RGB(hex: 0x020A04), RGB(hex: 0x3CFF7A), RGB(hex: 0x3CFF7A))
        case .amber: (RGB(hex: 0x140C00), RGB(hex: 0xFFB000), RGB(hex: 0xFFB000))
        case .cyber: (RGB(hex: 0x040B13), RGB(hex: 0xE6F7FF), RGB(hex: 0x4DF3FF))
        case .unix: (RGB(hex: 0x101010), RGB(hex: 0xE4E4DC), RGB(hex: 0x8CC8FF))
        case .retro: (RGB(hex: 0xD9D5C7), RGB(hex: 0x141414), RGB(hex: 0x141414))
        case .dos: (RGB(hex: 0x0000A8), RGB(hex: 0xF5F5F5), RGB(hex: 0xFFFF55))
        }
    }

    var border: TerminalBorder {
        switch self {
        case .matrix, .cyber, .retro: .single
        case .amber, .dos: .double
        case .unix: .none
        }
    }
}

/// A look resolved against Terminal Studio: everything a terminal view draws with.
struct TerminalKit: Sendable {
    let look: TerminalLook
    let options: TerminalOptions
    let screenRGB: RGB
    let inkRGB: RGB
    let accentRGB: RGB

    init(_ look: TerminalLook, _ options: TerminalOptions) {
        self.look = look
        self.options = options
        let own = look.colours
        if let chosen = options.phosphor.colours(custom: RGB(hexString: options.customHex) ?? own.ink) {
            (screenRGB, inkRGB, accentRGB) = (chosen.screen, chosen.ink, chosen.ink)
        } else {
            (screenRGB, inkRGB, accentRGB) = own
        }
    }

    /// The kit with the person's current Terminal Studio choices.
    @MainActor static func current(_ look: TerminalLook) -> TerminalKit { TerminalKit(look, AppearanceStore.shared.terminal) }

    /// The terminal Home layout's look, for the pieces that are part of Home (chips, top bar).
    @MainActor static var home: TerminalKit? { AppearanceStore.shared.homeStyle.terminalLook.map { current($0) } }

    /// The mini player's and tab bar's look: the Home layout's, when that is a terminal one and
    /// "Match the bars" is on.
    @MainActor static var bars: TerminalKit? {
        let store = AppearanceStore.shared
        guard store.terminal.matchesBars, let look = store.homeStyle.terminalLook else { return nil }
        return current(look)
    }

    /// A player's or Library layout's look: the Home layout's colours when "Match colours to Home"
    /// is on and Home is a terminal one, its own otherwise.
    @MainActor static func paired(_ look: TerminalLook) -> TerminalKit { bars ?? current(look) }

    var isLight: Bool { screenRGB.luminance > 0.5 }
    var scheme: ColorScheme { isLight ? .light : .dark }
    var screen: Color { screenRGB.color }
    var ink: Color { inkRGB.color }
    var accent: Color { accentRGB.color }
    var dim: Color { inkRGB.mixed(screenRGB, options.contrast.fade).color }
    var faint: Color { inkRGB.mixed(screenRGB, options.contrast == .maximum ? 0.45 : 0.75).color }
    /// A raised surface (Retro System's windows).
    var paper: Color { (isLight ? screenRGB.mixed(RGB(hex: 0xFFFFFF), 0.8) : screenRGB.mixed(inkRGB, 0.05)).color }
    var rowHeight: CGFloat { options.density.rowHeight }
    var border: TerminalBorder { options.border == .automatic ? look.border : options.border }

    func font(_ style: Font.TextStyle = .subheadline, _ weight: Font.Weight = .regular) -> Font {
        .system(style, design: .monospaced, weight: weight)
    }
}

// MARK: - Pieces

/// A rectangle with its top-right and bottom-left corners cut (Cyber Terminal).
struct NotchShape: InsettableShape {
    var cut: CGFloat = 14
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + cut))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + cut, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - cut))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> NotchShape { NotchShape(cut: cut, inset: inset + amount) }
}

/// The frame around a panel, in the border style chosen.
struct TerminalFrame: View {
    let kit: TerminalKit

    var body: some View {
        let colour = kit.look == .cyber ? kit.accent : kit.ink
        switch kit.border {
        case .none:
            EmptyView()
        case .double:
            ZStack {
                shape(0, colour, StrokeStyle(lineWidth: 1))
                shape(3, colour, StrokeStyle(lineWidth: 1))
            }
        case .dashed:
            shape(0, colour, StrokeStyle(lineWidth: 1, dash: [4, 3]))
        case .single, .automatic:
            shape(0, colour, StrokeStyle(lineWidth: kit.look == .retro ? 2 : 1))
        }
    }

    @ViewBuilder
    private func shape(_ inset: CGFloat, _ colour: Color, _ stroke: StrokeStyle) -> some View {
        if kit.look == .cyber {
            NotchShape().inset(by: inset + 0.5).stroke(colour, style: stroke)
        } else {
            Rectangle().inset(by: inset + stroke.lineWidth / 2).stroke(colour, style: stroke)
        }
    }
}

/// A boxed section. A title sits on the top edge, or in a window bar for Retro System.
struct TerminalPanel<Content: View>: View {
    let kit: TerminalKit
    var title: String?
    var padding: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        if kit.look == .retro {
            VStack(spacing: 0) {
                if let title {
                    HStack(spacing: 8) {
                        stripes
                        Text(title).font(kit.font(.caption, .bold)).lineLimit(1).fixedSize()
                        stripes
                    }
                    .padding(.horizontal, 8)
                    .frame(minHeight: 28)
                    .overlay(alignment: .bottom) { Rectangle().fill(kit.ink).frame(height: 2) }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                content.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(kit.paper)
            .overlay { TerminalFrame(kit: kit) }
            .background(Rectangle().fill(kit.ink).offset(x: 4, y: 4))
        } else {
            content
                .padding(padding)
                .padding(.top, title == nil ? 0 : 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay { TerminalFrame(kit: kit) }
                .overlay(alignment: .topLeading) {
                    if let title {
                        Text(title)
                            .font(kit.font(.footnote, .bold))
                            .foregroundStyle(kit.accent)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .background(kit.screen)
                            .padding(.leading, 12)
                            .alignmentGuide(.top) { $0.height / 2 }
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .padding(.top, title == nil ? 0 : 8)
        }
    }

    private var stripes: some View {
        VStack(spacing: 2) {
            ForEach(0..<4, id: \.self) { _ in Rectangle().fill(kit.ink).frame(height: 1.5) }
        }
        .accessibilityHidden(true)
    }
}

/// Still scanlines, drawn once. Never takes a touch.
struct TerminalScanlines: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            var y: CGFloat = 2
            while y < size.height {
                path.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                y += 3
            }
            context.fill(path, with: .color(.black.opacity(0.24)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A cover in a hard frame; grey in the looks that have no colour of their own.
struct TerminalCover: View {
    let kit: TerminalKit
    let url: String?
    var pixels = ArtworkSize.row

    var body: some View {
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipped()
            .grayscale(kit.look == .retro || kit.look == .matrix || kit.look == .amber ? 1 : 0)
            .colorMultiply(kit.look == .matrix || kit.look == .amber ? kit.ink : .white)
            .overlay { Rectangle().strokeBorder(kit.ink.opacity(0.8), lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

/// A progress bar of square segments.
struct TerminalSegments: View {
    let kit: TerminalKit
    let fraction: Double
    var count = 24
    var height: CGFloat = 10

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle().fill(Double(index) < fraction * Double(count) ? kit.accent : kit.faint)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A square key with a text label. `filled` marks the main one.
struct TerminalKey: View {
    let kit: TerminalKit
    let text: String
    let label: String
    var filled = false
    var height: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(kit.font(.subheadline, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(filled ? kit.screen : kit.ink)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(filled ? kit.accent : Color.clear)
                .overlay { TerminalFrame(kit: kit) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Minutes and seconds.
func terminalTime(_ seconds: TimeInterval) -> String {
    let s = max(Int(seconds.isFinite ? seconds : 0), 0)
    return String(format: "%d:%02d", s / 60, s % 60)
}
