import BitChordCore
import SwiftUI

// The three design lines of the Experimental Collection. A line is one visual language, offered as
// separate choices: a Home layout, a player, a mini player, a Library layout, a background, a set of
// themes and a pack that applies them together. Layouts draw in whatever theme is on, so any part
// can be mixed with any other. Everything is still: no blur, no looping animation.

enum DesignLine: String, CaseIterable, Identifiable, Sendable {
    case dot, brutal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dot: "Dot Matrix"
        case .brutal: "Neo Brutalism"
        }
    }

    var symbol: String {
        switch self {
        case .dot: "circle.grid.3x3.fill"
        case .brutal: "square.on.square"
        }
    }

    /// Covers are drained of colour.
    var greyscale: Bool { self == .dot }

    var home: HomeStyle {
        switch self {
        case .dot: .dotWidgets
        case .brutal: .brutalPoster
        }
    }

    var player: PlayerStyle {
        switch self {
        case .dot: .dotTurntable
        case .brutal: .brutalSlab
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .dot: .dotIndex
        case .brutal: .cardStacks
        }
    }

    var miniPlayer: MiniPlayerStyle {
        switch self {
        case .dot: .discPill
        case .brutal: .stickerBar
        }
    }

    var background: AppBackground {
        switch self {
        case .dot: .dotField
        case .brutal: .gridPaper
        }
    }

    /// The line's themes, the pack's own first.
    var themes: [ThemeID] { ThemeID.lineThemes.filter { $0.value.line == self }.map(\.key).sorted { $0.order < $1.order } }
}

// MARK: - Themes

struct LineTheme: Sendable {
    let line: DesignLine
    let title: String
    let light: Bool
    let canvas: UInt32
    let elevated: UInt32
    let accent: UInt32

    init(_ line: DesignLine, _ title: String, _ canvas: UInt32, _ elevated: UInt32, _ accent: UInt32, light: Bool = false) {
        self.line = line
        self.title = title
        self.light = light
        self.canvas = canvas
        self.elevated = elevated
        self.accent = accent
    }
}

extension ThemeID {
    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    static let lineThemes: [ThemeID: LineTheme] = [
        .dotDark: LineTheme(.dot, "Dot Dark", 0x000000, 0x18181A, 0xFF3B41),
        .dotLight: LineTheme(.dot, "Dot Light", 0xEDEDEB, 0xFFFFFF, 0xC8161C, light: true),
        .dotCrimson: LineTheme(.dot, "Dot Crimson", 0x2A0507, 0x451013, 0xFF5A5E),
        .dotSmoke: LineTheme(.dot, "Dot Transparent", 0x2A3036, 0x454C54, 0xFF5A5E),
        .brutalBanana: LineTheme(.brutal, "Banana", 0xFFD93D, 0xFFFDF4, 0xFF5A36, light: true),
        .brutalBlue: LineTheme(.brutal, "Blue Grid", 0xB9D4FF, 0xFFFFFF, 0xD6258F, light: true),
        .brutalCream: LineTheme(.brutal, "Cream Block", 0xF6EFDF, 0xFFFFFF, 0x1F7A32, light: true),
        .brutalNight: LineTheme(.brutal, "Night Block", 0x141414, 0x2A2A2A, 0xC6FF3D),
    ]
}

// MARK: - Type

extension DesignLine {
    /// A display heading in the line's lettering.
    @ViewBuilder
    func heading(_ text: String, size: CGFloat) -> some View {
        Group {
            switch self {
            case .dot where DotText.canDraw(text):
                DotText(text: text, height: size * 0.82)
            case .brutal:
                Text(text.uppercased()).font(.system(size: size, weight: .black))
            default:
                Text(text).font(.system(size: size, weight: .bold))
            }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Capitals and figures drawn as a 5 × 7 dot grid, VELORA's own lettering for Dot Matrix.
struct DotText: View {
    let text: String
    var height: CGFloat

    private static let glyphs: [Character: [UInt8]] = [
        "A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
        "D": [30, 17, 17, 17, 17, 17, 30], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
        "G": [14, 17, 16, 23, 17, 17, 15], "H": [17, 17, 17, 31, 17, 17, 17], "I": [14, 4, 4, 4, 4, 4, 14],
        "J": [7, 2, 2, 2, 2, 18, 12], "K": [17, 18, 20, 24, 20, 18, 17], "L": [16, 16, 16, 16, 16, 16, 31],
        "M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 21, 19, 17, 17, 17], "O": [14, 17, 17, 17, 17, 17, 14],
        "P": [30, 17, 17, 30, 16, 16, 16], "Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17],
        "S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4], "U": [17, 17, 17, 17, 17, 17, 14],
        "V": [17, 17, 17, 17, 17, 10, 4], "W": [17, 17, 17, 21, 21, 21, 10], "X": [17, 17, 10, 4, 10, 17, 17],
        "Y": [17, 17, 10, 4, 4, 4, 4], "Z": [31, 1, 2, 4, 8, 16, 31],
        "0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31],
        "3": [31, 2, 4, 2, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
        "6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14],
        "9": [14, 17, 17, 15, 1, 2, 12], ":": [0, 4, 4, 0, 4, 4, 0], " ": [0, 0, 0, 0, 0, 0, 0],
        "-": [0, 0, 0, 31, 0, 0, 0], ".": [0, 0, 0, 0, 0, 12, 12],
        "a": [0, 0, 14, 1, 15, 17, 15], "b": [16, 16, 22, 25, 17, 17, 30], "c": [0, 0, 14, 16, 16, 17, 14],
        "d": [1, 1, 13, 19, 17, 17, 15], "e": [0, 0, 14, 17, 31, 16, 14], "f": [6, 9, 8, 28, 8, 8, 8],
        "g": [0, 15, 17, 17, 15, 1, 14], "h": [16, 16, 22, 25, 17, 17, 17], "i": [4, 0, 12, 4, 4, 4, 14],
        "j": [2, 0, 6, 2, 2, 18, 12], "k": [16, 16, 18, 20, 24, 20, 18], "l": [12, 4, 4, 4, 4, 4, 14],
        "m": [0, 0, 26, 21, 21, 17, 17], "n": [0, 0, 22, 25, 17, 17, 17], "o": [0, 0, 14, 17, 17, 17, 14],
        "p": [0, 0, 30, 17, 30, 16, 16], "q": [0, 0, 13, 19, 15, 1, 1], "r": [0, 0, 22, 25, 16, 16, 16],
        "s": [0, 0, 14, 16, 14, 1, 30], "t": [8, 8, 28, 8, 8, 9, 6], "u": [0, 0, 17, 17, 17, 19, 13],
        "v": [0, 0, 17, 17, 17, 10, 4], "w": [0, 0, 17, 17, 21, 21, 10], "x": [0, 0, 17, 10, 4, 10, 17],
        "y": [0, 0, 17, 17, 15, 1, 14], "z": [0, 0, 31, 2, 4, 8, 31],
        "♡": [0, 10, 21, 17, 10, 4, 0], "&": [12, 18, 20, 8, 21, 18, 13],
    ]

    /// Capitals and small letters each have their own shapes; anything else the grid lacks falls
    /// back to the capital.
    private static func glyph(_ character: Character) -> [UInt8]? {
        glyphs[character] ?? character.uppercased().first.flatMap { glyphs[$0] }
    }

    static func canDraw(_ text: String) -> Bool { text.allSatisfy { glyph($0) != nil } }

    var body: some View {
        let characters = Array(text)
        let pitch = height / 7
        let width = max(CGFloat(characters.count) * 6 - 1, 1) * pitch
        Canvas { context, size in
            let step = min(size.width / (width / pitch), size.height / 7)
            var dots = Path()
            for (index, character) in characters.enumerated() {
                for (row, bits) in (Self.glyph(character) ?? []).enumerated() {
                    for column in 0..<5 where bits & (16 >> column) != 0 {
                        dots.addEllipse(in: CGRect(x: CGFloat(index * 6 + column) * step, y: CGFloat(row) * step,
                                                   width: step * 0.9, height: step * 0.9))
                    }
                }
            }
            context.fill(dots, with: .foreground)
        }
        .aspectRatio(width / height, contentMode: .fit)
        .frame(maxWidth: width, maxHeight: height)
        .accessibilityLabel(text)
    }
}

// MARK: - Surfaces

/// The line's card: what every panel, row group and bar of the line is made of.
struct LineSurface: ViewModifier {
    let line: DesignLine
    var radius: CGFloat?
    /// A fill of its own (a Neo Brutalism block, an accent panel).
    var fill: Color?

    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var dark: Bool { scheme == .dark }

    func body(content: Content) -> some View {
        switch line {
        case .dot:
            content.background(shape(24).fill(fill ?? theme.elevatedColor))
        case .brutal:
            content
                .background(Rectangle().fill(fill ?? theme.elevatedColor))
                .overlay(Rectangle().strokeBorder(Color.primary, lineWidth: 3))
                .background(Rectangle().fill(Color.primary).offset(x: 5, y: 5))
        }
    }

    private func shape(_ fallback: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius ?? fallback, style: .continuous)
    }
}

extension View {
    func lineSurface(_ line: DesignLine, radius: CGFloat? = nil, fill: Color? = nil) -> some View {
        modifier(LineSurface(line: line, radius: radius, fill: fill))
    }
}

extension AppearanceTheme {
    /// Black or white, whichever reads on the accent.
    var onAccent: Color { accent.luminance > 0.45 ? .black : .white }
}

// MARK: - Keys

/// A control in the line's shape. `primary` is play and pause.
struct LineKey: View {
    let line: DesignLine
    let symbol: String
    let label: String
    var size: CGFloat = 48
    var primary = false
    var active = false
    let action: () -> Void

    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(primary ? theme.onAccent : (active ? theme.accentColor : .primary))
                .frame(width: size, height: size)
                .background { plate }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    @ViewBuilder
    private var plate: some View {
        switch line {
        case .dot:
            Circle().fill(primary ? theme.accentColor : theme.elevatedColor)
        case .brutal:
            Rectangle().fill(Color.primary).offset(x: 4, y: 4)
            Rectangle().fill(primary ? theme.accentColor : theme.elevatedColor)
            Rectangle().strokeBorder(Color.primary, lineWidth: 3)
        }
    }
}

// MARK: - Seek

/// The line's progress bar: tap or drag to move, and VoiceOver can step it.
struct LineSeek: View {
    let line: DesignLine

    @Environment(AppModel.self) private var app
    @Environment(\.appearanceTheme) private var theme
    @State private var dragged: Double?

    var body: some View {
        let player = app.player
        let duration = max(player.duration, 0)
        let fraction = dragged ?? (duration > 0 ? min(player.position / duration, 1) : 0)
        VStack(spacing: 4) {
            GeometryReader { proxy in
                track(fraction: fraction)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { dragged = min(max($0.location.x / max(proxy.size.width, 1), 0), 1) }
                        .onEnded { _ in
                            if let dragged, duration > 0 { player.seek(to: dragged * duration) }
                            dragged = nil
                        })
            }
            .frame(height: 32)
            HStack {
                Text(Self.time(fraction * duration))
                Spacer()
                Text("-" + Self.time(duration - fraction * duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .disabled(player.controlsLocked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Self.time(fraction * duration)) of \(Self.time(duration))")
        .accessibilityAdjustableAction { direction in
            let step: Double = direction == .increment ? 15 : -15
            player.seek(to: min(max(player.position + step, 0), duration))
        }
    }

    static func time(_ seconds: Double) -> String {
        let total = Int(max(seconds.isFinite ? seconds : 0, 0))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func track(fraction: Double) -> some View {
        Canvas { context, size in
            let played = theme.accentColor
            let rest = Color.primary.opacity(0.22)
            let reach = size.width * fraction
            func bars(width: CGFloat, gap: CGFloat, height: (Int) -> CGFloat) {
                for index in 0..<Int(size.width / (width + gap)) {
                    let x = CGFloat(index) * (width + gap)
                    let h = height(index)
                    context.fill(Path(CGRect(x: x, y: (size.height - h) / 2, width: width, height: h)),
                                 with: .color(x < reach ? played : rest))
                }
            }
            func bar(_ h: CGFloat, radius: CGFloat) {
                let y = (size.height - h) / 2
                context.fill(Path(roundedRect: CGRect(x: 0, y: y, width: size.width, height: h), cornerRadius: radius), with: .color(rest))
                context.fill(Path(roundedRect: CGRect(x: 0, y: y, width: reach, height: h), cornerRadius: radius), with: .color(played))
            }
            switch line {
            case .dot: bars(width: 6, gap: 3) { _ in 14 }
            case .brutal:
                bar(24, radius: 0)
                context.stroke(Path(CGRect(x: 1.5, y: (size.height - 24) / 2, width: size.width - 3, height: 24)),
                               with: .color(.primary), lineWidth: 3)
            }
        }
    }
}

// MARK: - Backgrounds

extension AppBackground {
    var line: DesignLine? { DesignLine.allCases.first { $0.background == self } }
}

/// A line's still backdrop, drawn once over the theme's canvas.
struct LineBackdrop: View {
    let line: DesignLine
    let accent: Color
    let dark: Bool

    var body: some View {
        let ink = dark ? Color.white : Color.black
        Canvas(rendersAsynchronously: true) { context, size in
            let w = size.width, h = size.height
            func glow(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
                let center = CGPoint(x: w * x, y: h * y)
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: center,
                                                   startRadius: 0, endRadius: w * radius))
            }
            func grid(_ step: CGFloat, _ opacity: Double) {
                var path = Path()
                for x in stride(from: 0, through: w, by: step) { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: h)) }
                for y in stride(from: 0, through: h, by: step) { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: w, y: y)) }
                context.stroke(path, with: .color(ink.opacity(opacity)), lineWidth: 1)
            }
            func dots(_ step: CGFloat, _ side: CGFloat, _ opacity: Double) {
                var path = Path()
                for x in stride(from: step / 2, to: w, by: step) {
                    for y in stride(from: step / 2, to: h, by: step) { path.addEllipse(in: CGRect(x: x, y: y, width: side, height: side)) }
                }
                context.fill(path, with: .color(ink.opacity(opacity)))
            }
            switch line {
            case .dot: dots(14, 2, 0.18)
            case .brutal: grid(24, 0.12)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Picker order

// The default leads each picker, then Dot Matrix where it can be found, with
// Neo Brutalism in the middle of the older layouts.

private func pickerOrder<Item: Equatable>(_ all: [Item], first: Item, line: (Item) -> DesignLine?) -> [Item] {
    let rest = all.filter { $0 != first && line($0) == nil }
    let brutal = all.filter { line($0) == .brutal }
    let leading = all.filter { line($0) == .dot }
    let middle = rest.count / 2
    return [first] + leading + rest[..<middle] + brutal + rest[middle...]
}

extension HomeStyle {
    static var pickerOrder: [HomeStyle] {
        BitChord.pickerOrder(allCases.filter { !$0.isTerminal }, first: .default, line: \.line)
    }
}

extension PlayerStyle {
    static var pickerOrder: [PlayerStyle] {
        BitChord.pickerOrder(allCases.filter { !$0.isTerminal }, first: .default, line: \.line)
    }
}

extension LibraryAppearance {
    static var pickerOrder: [LibraryAppearance] { BitChord.pickerOrder(allCases, first: .standard, line: \.line) }
}

extension ExperiencePack {
    /// Essential, the recommended one, leads.
    static var pickerOrder: [ExperiencePack] {
        var order = BitChord.pickerOrder(allCases.filter { !homePacks.contains($0) }, first: allCases[0], line: \.line)
        order.insert(contentsOf: homePacks, at: 1)
        return order
    }
}
