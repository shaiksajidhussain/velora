import VeloraCore
import SwiftUI

// The Prism Home (github.com/rezapranata089-bit/Prism, GPL-3.0, like this app): glowing fluid
// blob cards for the mixes and Top Picks, a 3:4 portrait Top Picks card with its label above, plain
// cover cards, and song rows in pages of four with a "⋮" on each. The feed is HomeScreen's own, in
// its order, with the same open and menu actions.

extension HomeStyle {
    var isPrism: Bool { self == .prism }
}

extension Color {
    /// This colour moved a share of the way to another, in sRGB.
    func prismBlend(with other: Color, _ amount: Double) -> Color {
        var a: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0), b = a
        UIColor(self).getRed(&a.0, green: &a.1, blue: &a.2, alpha: &a.3)
        UIColor(other).getRed(&b.0, green: &b.1, blue: &b.2, alpha: &b.3)
        let t = CGFloat(amount)
        return Color(red: Double(a.0 + (b.0 - a.0) * t), green: Double(a.1 + (b.1 - a.1) * t), blue: Double(a.2 + (b.2 - a.2) * t))
    }
}

// MARK: - Palettes

/// Per-mix colours, after Prism's MixCoverShelf: each kind of mix has its own hue.
enum PrismPalette {
    private static func hex(_ values: [UInt32]) -> [Color] {
        values.map { Color(red: Double(($0 >> 16) & 0xFF) / 255, green: Double(($0 >> 8) & 0xFF) / 255, blue: Double($0 & 0xFF) / 255) }
    }

    private static let pink = hex([0xFF0055, 0xF00035, 0xFF696F, 0xFF9B91, 0xFFB0B8])
    private static let purple = hex([0x5B1FD1, 0x8E2DE2, 0xB65CFF, 0x3A1C71, 0xD27BFF])
    private static let teal = hex([0x1E5AA8, 0x2BB3B1, 0x4FD1B5, 0x3A8DDE, 0x8FE3E0])
    private static let indigo = hex([0x0A1FD6, 0x2F6BFF, 0x5FA8FF, 0x1A1F8F, 0x8FC3FF])
    private static let orange = hex([0xE8431C, 0xFF7A1A, 0xFFC53D, 0xD62E1F, 0xFF9A5C])
    private static let green = hex([0x12B886, 0x2EC4B6, 0x5BE3A5, 0x0B7A75, 0x9AF0C4])
    private static var cycle: [[Color]] { [teal, orange, indigo, green, purple] }

    /// The five colours for a mix, by its name.
    static func base(for title: String) -> [Color] {
        let t = title.lowercased()
        if t.contains("supermix") || t.contains("new release") || t.contains("new music") { return pink }
        if t.contains("discover") || t.contains("favorite") || t.contains("favourite") { return purple }
        if t.contains("chill") { return teal }
        if t.contains("get up") { return orange }
        if t.contains("friends") { return indigo }
        if t.contains("replay") { return green }
        let digits = t.filter(\.isNumber)
        let n = Int(digits) ?? Int(truncatingIfNeeded: abs(stableHash(t)))
        return cycle[abs(n) % cycle.count]
    }

    /// Two colours (a mood) grown into five.
    static func base(from pair: [Color]) -> [Color] {
        let a = pair.first ?? .blue, b = pair.last ?? a
        return [a, b, b.prismBlend(with: .white, 0.4), a.prismBlend(with: .black, 0.15), b.prismBlend(with: .black, 0.2)]
    }

    /// Dark and light steps, so the blobs have a shadow and a highlight rather than one flat colour.
    static func contrast(_ base: [Color]) -> [Color] {
        func at(_ i: Int) -> Color { base[i % base.count] }
        return [at(3).prismBlend(with: .black, 0.62), at(1), at(2).prismBlend(with: .white, 0.45), at(0), at(0).prismBlend(with: .black, 0.35)]
    }

    /// 0...1, steady for a title, so every card drifts differently but a mix always looks the same.
    static func seed(_ title: String) -> Double {
        var h = UInt32(truncatingIfNeeded: stableHash(title.trimmingCharacters(in: .whitespaces).lowercased()))
        h ^= h >> 16; h = h &* 0x45d9f3b; h ^= h >> 16; h = h &* 0x45d9f3b; h ^= h >> 16
        return Double((h & 0x7fffffff) % 1000) / 1000
    }

    private static func stableHash(_ s: String) -> Int {
        var h: UInt64 = 1469598103934665603
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return Int(truncatingIfNeeded: h & 0x7fffffff)
    }

    /// "Chill Mix" -> ("Chill", "Mix"); "My Mix 1" -> ("My Mix", "1").
    static func split(_ title: String) -> (name: String, tail: String?) {
        let words = title.split(separator: " ").map(String.init)
        if words.count >= 2, let last = words.last, last.caseInsensitiveCompare("Mix") == .orderedSame || last.allSatisfy(\.isNumber) {
            return (words.dropLast().joined(separator: " "), last)
        }
        return (title.trimmingCharacters(in: .whitespaces), nil)
    }
}

// MARK: - Fluid art

/// The glowing blob backdrop: a mesh of the mix's colours whose inner points drift slowly.
enum PrismDebug {
    /// `-prismStill`: the blobs hold still, to tell what their motion costs.
    static let still = ProcessInfo.processInfo.arguments.contains("-prismStill")
}

struct PrismFluid: View {
    let palette: [Color]
    var seed: Double = 0
    var animated = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var liquidity: Double { AppearanceStore.shared.liquidity }

    init(title: String, animated: Bool = true) {
        palette = PrismPalette.contrast(PrismPalette.base(for: title))
        seed = PrismPalette.seed(title)
        self.animated = animated
    }

    init(pair: [Color], key: String, animated: Bool = true) {
        palette = PrismPalette.contrast(PrismPalette.base(from: pair))
        seed = PrismPalette.seed(key)
        self.animated = animated
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !animated || reduceMotion || PrismDebug.still)) { context in
            let t = context.date.timeIntervalSinceReferenceDate * (0.45 + 1.3 * liquidity) + seed * 60
            if #available(iOS 18.0, *) {
                mesh(t)
            } else {
                blobs(t)
            }
        }
        // One flattened layer per blob, so the edge fade and scrolling don't re-composite a live
        // mesh every frame.
        .drawingGroup()
    }

    @available(iOS 18.0, *)
    private func mesh(_ t: Double) -> some View {
        let reach = 0.3 + 1.4 * liquidity
        let drift = { (phase: Double, amount: Double) -> Float in Float(sin(t + phase) * amount * reach) }
        return MeshGradient(
            width: 3, height: 3,
            points: [
                [0, 0], [0.5 + drift(seed * 5, 0.22), 0], [1, 0],
                [0, 0.5 + drift(seed * 7 + 1, 0.22)], [0.5 + drift(2 + seed * 4, 0.3), 0.5 + drift(4 + seed * 2, 0.3)], [1, 0.5 + drift(seed * 3 + 3, 0.22)],
                [0, 1], [0.5 + drift(seed * 9 + 5, 0.22), 1], [1, 1],
            ],
            colors: [palette[2], palette[1], palette[3],
                     palette[4], palette[0], palette[2],
                     palette[1], palette[3], palette[4]]
        )
    }

    /// iOS 17: the same glow as soft radial blobs on a dark base.
    private func blobs(_ t: Double) -> some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                palette[4]
                ForEach(0..<4, id: \.self) { i in
                    let k = Double(i)
                    Circle()
                        .fill(palette[(i + 1) % palette.count])
                        .frame(width: w * 0.9, height: w * 0.9)
                        .blur(radius: w * 0.22)
                        .position(x: w * (0.5 + (0.12 + 0.3 * liquidity) * sin(t * (0.9 + 0.3 * k) + k * 1.7)),
                                  y: h * (0.5 + (0.12 + 0.3 * liquidity) * cos(t * (0.8 + 0.25 * k) + k * 2.3)))
                }
            }
            .clipped()
        }
    }
}

// MARK: - Edge fade

extension View {
    /// Cards sliding off the page's side edges fade out into the background instead of being cut
    /// off hard. A plain alpha fade: a frosted layer over the row showed as a pale band.
    func prismEdgeBlur() -> some View {
        mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.07),
                                    .init(color: .black, location: 0.93), .init(color: .clear, location: 1)],
                            startPoint: .leading, endPoint: .trailing))
    }
}

// MARK: - Taps

extension View {
    func prismTap(_ item: ShelfItem, id: String = "shelfCard", onOpen: @escaping (ShelfItem) -> Void,
                   onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

// MARK: - Top Picks card

/// A Top Picks card as Prism draws it: the label above, then a 3:4 card. Stations, moods and
/// mixes are fluid blobs with the name big in the middle and a line at the foot; releases and
/// artists show their picture with its lower edge running on, out of focus, behind the caption.
struct PrismPickCard: View {
    let pick: TopPick
    let title: String
    let width: CGFloat
    let busy: Bool

    private var height: CGFloat { width / 0.75 }
    private let corner: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(pick.eyebrow).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).lineLimit(1)
            card
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 0.5))
                .overlay { if busy, pick.kind != .randomPlay { ProgressView().controlSize(.large).tint(.white) } }
                .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
        .frame(width: width, alignment: .leading)
    }

    @ViewBuilder private var card: some View {
        switch pick.kind {
        case .replay:
            RewrapCardArt(covers: pick.covers, width: width)
                .overlay(alignment: .bottomLeading) {
                    Text(title)
                        .font(.inter(20, .semibold, relativeTo: .title3))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .padding(14)
                }
        case .randomPlay:
            RandomPlayCardArt(width: width, covers: pick.covers)
        case .station:
            blob(PrismFluid(title: "Made for you Station"), name: title)
        case .discovery:
            blob(PrismFluid(title: "Discover Mix"), name: title)
        case .mood(let mood):
            blob(PrismFluid(pair: mood.colors, key: title), name: title)
        case .mix:
            blob(PrismFluid(title: title), name: title)
        default:
            photo
        }
    }

    private func blob(_ fluid: PrismFluid, name: String) -> some View {
        let parts = PrismPalette.split(name)
        return ZStack {
            fluid
            LinearGradient(stops: [.init(color: .clear, location: 0.6), .init(color: .black.opacity(0.16), location: 0.78),
                                   .init(color: .black.opacity(0.42), location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Text(parts.name).font(.inter(34, .semibold, relativeTo: .body)).lineLimit(2).minimumScaleFactor(0.7)
                if let tail = parts.tail { Text(tail).font(.inter(34, .regular, relativeTo: .body)).opacity(0.92) }
            }
            .multilineTextAlignment(.center)
            .shadow(color: .black.opacity(0.28), radius: 8, y: 2)
            .padding(.horizontal, 18)
        }
        .overlay(alignment: .topTrailing) {
            Text("Music").font(.inter(14, .medium, relativeTo: .body)).opacity(0.95).padding(12)
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Made for You").font(.inter(13, .medium, relativeTo: .body)).opacity(0.92).lineLimit(1)
                Text(description(for: name)).font(.inter(13, .regular, relativeTo: .body)).opacity(0.88).lineLimit(2)
            }
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            .padding(.horizontal, 18).padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
    }

    private func description(for name: String) -> String {
        let t = name.lowercased()
        if t.contains("new music") || t.contains("new release") { return "Fresh releases picked for you, updated often." }
        if t.contains("chill") { return "Laid-back tracks to unwind to, picked from what you love." }
        if t.contains("friends") { return "Songs to share with friends, tuned to your taste." }
        if t.contains("get up") { return "High-energy tracks to get you moving." }
        if t.contains("favorite") || t.contains("favourite") { return "The songs you keep coming back to, all in one mix." }
        if t.contains("replay") { return "Your recent listening, ready to play again." }
        if case .mood = pick.kind { return "A mood picked from what you listen to." }
        return "A mix made just for you, from the music you love."
    }

    private var photo: some View {
        ZStack(alignment: .top) {
            ArtworkImage(pick.image, pixels: 360, cornerRadius: 0)
                .frame(width: width, height: height)
                .blur(radius: 26)
                .scaleEffect(1.25)
                .clipped()
            LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            ArtworkImage(pick.image, pixels: 720, cornerRadius: 0)
                .frame(width: width, height: width)
            VStack(alignment: .leading, spacing: 2) {
                Spacer(minLength: width)
                Text(pick.eyebrow).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.white.opacity(0.62)).lineLimit(1)
                Text(title).font(.inter(17, .medium, relativeTo: .body)).foregroundStyle(.white).lineLimit(2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).padding(.top, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Shelves

struct PrismShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var isMix: Bool {
        let t = shelf.title.lowercased()
        // Only real mixes get the glowing blobs; "Albums for you" and the like keep their covers.
        if t.contains("album") || t.contains("single") || t.contains("video") || t.contains("playlist") { return false }
        return t.contains("mix") || t.contains("made for") || t.contains("daily") || t.contains("discover")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShowcaseShelfHeader(style: style, shelf: shelf)
            if shelf.isMostlySongs {
                songPages
            } else if isMix {
                run(spacing: 12) { item in blobTile(item) }
            } else {
                run(spacing: 14) { item in coverCard(item) }
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func run<Card: View>(spacing: CGFloat, @ViewBuilder _ card: @escaping (ShelfItem) -> Card) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: spacing) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    card(item)
                        .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
        .prismEdgeBlur()
    }

    /// A cover, with its name and artist under it.
    private func coverCard(_ item: ShelfItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                .frame(width: 150, height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.08), lineWidth: 0.5))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .frame(width: 150, alignment: .leading)
        .prismTap(item, onOpen: onOpen, onMenu: onMenu)
    }

    /// A mix: the glowing blob with its name, and the name and artists below.
    private func blobTile(_ item: ShelfItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                PrismFluid(title: item.title)
                LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Music").font(.inter(12, .medium, relativeTo: .body)).opacity(0.9)
                    Text(item.title).font(.inter(19, .semibold, relativeTo: .body)).lineLimit(3)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
                .padding(12)
            }
            .frame(width: 150, height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .frame(width: 150, alignment: .leading)
        .prismTap(item, onOpen: onOpen, onMenu: onMenu)
    }

    /// Songs: four to a page, a hairline between rows, a "⋮" on each; the next page peeks in.
    private var songPages: some View {
        let pages = stride(from: 0, to: shelf.items.count, by: 4).map { Array(shelf.items[$0..<min($0 + 4, shelf.items.count)]) }
        let pageWidth = width - BrowseMetrics.gutter * 2 - (pages.count > 1 ? 28 : 0)
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
                    VStack(spacing: 0) {
                        ForEach(Array(page.enumerated()), id: \.offset) { position, item in
                            songRow(item, divider: position < page.count - 1)
                        }
                    }
                    .frame(width: pageWidth)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }

    private func songRow(_ item: ShelfItem, divider: Bool) -> some View {
        HStack(spacing: 12) {
            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 0)
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { onMenu?(item) } label: {
                Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                    .font(.subheadline.weight(.bold)).foregroundStyle(.secondary)
                    .frame(width: 40, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.more)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { if divider { Divider().opacity(0.5).padding(.leading, 60) } }
        .contentShape(Rectangle())
        .prismTap(item, onOpen: onOpen, onMenu: onMenu)
    }
}

// MARK: - Hero

struct PrismHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        if shelf.items.isEmpty {
            EmptyView()
        } else {
            PrismShelfRow(style: style, shelf: shelf, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
        }
    }
}

/// Applies the Prism edge blur only when asked.
struct PrismEdgeBlur: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.prismEdgeBlur() } else { content }
    }
}
