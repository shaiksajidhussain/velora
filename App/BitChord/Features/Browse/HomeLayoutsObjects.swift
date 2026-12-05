import BitChordCore
import InnerTube
import SwiftUI

// The six object layouts: each draws the Home feed as a physical thing. Like the others they draw
// the feed HomeScreen loads, in its order, with the same open and menu actions, and follow the
// theme. Nothing moves by itself: the deck and the dial respond to the finger's scroll only.
//
// - Gallery Wall: covers in matted frames of mixed sizes, each with a museum placard.
// - Record Crate: sleeves with the disc half out, flipped through sideways.
// - Card Deck: each shelf a vertical deck: every card's band layered top to bottom, the front card whole.
// - Polaroid Wall: instant photos at a slight tilt, captioned by hand.
// - Radio Dial: a tuning scale with the cover under the needle large, then numbered presets.
// - Timeline: every shelf a stop on a thin rail running down the page.
// - Mixtape: every release a cassette, the cover on its label and two reels in the window.
// - Film Strip: covers as frames on a strip of film, sprocket holes and frame numbers on the edge.
// - Bookshelf: spines standing on a shelf, every fourth title facing out.
// - Ticket Stubs: each release on a ticket with Admit One and a numbered stub.

extension HomeStyle {
    /// The six object layouts, drawn by this file.
    var isObject: Bool {
        switch self {
        case .galleryWall, .recordCrate, .cardDeck, .polaroidWall, .radioDial, .timeline,
             .mixtape, .filmStrip, .bookshelf, .ticketStubs: true
        default: false
        }
    }
}

private extension View {
    func objectCard(_ item: ShelfItem, id: String, onOpen: @escaping (ShelfItem) -> Void, onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

/// Artwork filling whatever frame it is given.
private struct ObjectCover: View {
    let url: String?
    var pixels = ArtworkSize.card

    var body: some View {
        Color.clear
            .overlay { ArtworkImage(url, pixels: pixels, cornerRadius: 0) }
            .clipped()
    }
}

/// Title and subtitle under a card.
private struct Caption: View {
    let item: ShelfItem
    let width: CGFloat
    var centred = false

    var body: some View {
        VStack(alignment: centred ? .center : .leading, spacing: 2) {
            Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
            let sub = ShelfLocalization.cardSubtitle(item.subtitle)
            if !sub.isEmpty { Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
        }
        .frame(width: width, alignment: centred ? .center : .leading)
    }
}

/// The handwritten face Polaroid Wall captions in.
private func handwritten(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
    .custom("Noteworthy-Bold", size: size, relativeTo: style)
}

// MARK: - Pieces

/// Gallery Wall: a thin dark moulding, a pale mat, the cover inset; a placard below.
private struct FramedPiece: View {
    let item: ShelfItem
    let width: CGFloat
    let height: CGFloat
    var pixels = ArtworkSize.card

    var body: some View {
        let mat = max(6, width * 0.07)
        VStack(alignment: .leading, spacing: 8) {
            ObjectCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: width - mat * 2 - 6, height: height - mat * 2 - 6)
                .padding(mat)
                .background(Color(white: 0.96))
                .padding(3)
                .background(Color(white: 0.12))
                .shadow(color: .black.opacity(0.28), radius: 8, y: 6)
            Caption(item: item, width: width)
        }
        .frame(width: width, alignment: .leading)
    }
}

/// Record Crate: the vinyl, grooves and a label in the theme's accent.
private struct Disc: View {
    let side: CGFloat
    let label: Color

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(white: 0.18), Color(white: 0.04)], center: .center, startRadius: 0, endRadius: side / 2))
            ForEach([0.88, 0.74, 0.6], id: \.self) { r in
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 0.7).frame(width: side * r, height: side * r)
            }
            Circle().fill(label).frame(width: side * 0.34, height: side * 0.34)
            Circle().fill(Color.black).frame(width: side * 0.04, height: side * 0.04)
            // The rim catching the light, so the disc reads on a dark page too.
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.06)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// Record Crate: the sleeve with its disc half out to the right.
private struct Sleeve: View {
    let item: ShelfItem
    let side: CGFloat
    var pixels = ArtworkSize.card
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        ZStack(alignment: .leading) {
            Disc(side: side * 0.94, label: theme.accentColor).offset(x: side * 0.36)
            ObjectCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 6, x: 3, y: 4)
        }
        .frame(width: side * 1.32, height: side, alignment: .leading)
    }
}

/// Polaroid Wall: an instant photo, the caption in the wide white strip.
private struct Polaroid: View {
    let item: ShelfItem
    let width: CGFloat
    let tilt: Double
    var pixels = ArtworkSize.card

    var body: some View {
        let pad = width * 0.06
        VStack(spacing: 0) {
            ObjectCover(url: item.thumbnailUrl, pixels: pixels).frame(width: width - pad * 2, height: width - pad * 2)
            Text(item.title)
                .font(handwritten(max(12, width * 0.085), relativeTo: .caption))
                .foregroundStyle(Color(white: 0.16))
                .lineLimit(1)
                .padding(.horizontal, 4)
                .frame(width: width - pad * 2, height: width * 0.2)
        }
        .padding([.horizontal, .top], pad)
        .padding(.bottom, pad * 0.4)
        .background(Color(white: 0.97))
        .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
        .rotationEffect(.degrees(tilt))
    }

    /// The tilt each position takes: a hand pinning them up, never the same twice in a row.
    static func tilt(_ position: Int) -> Double { [-3, 2.5, -1.5, 3, -2.5, 1.5][position % 6] }
}

/// Card Deck: one card, the cover filling it, its text on a scrim at the foot.
private struct DeckCard: View {
    let item: ShelfItem
    let width: CGFloat
    let height: CGFloat
    var titleSize: CGFloat = 20

    var body: some View {
        ObjectCover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
            .frame(width: width, height: height)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.system(size: titleSize, weight: .bold)).foregroundStyle(.white).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.white.opacity(0.85)).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .padding(.top, 40)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.6))
            .shadow(color: .black.opacity(0.3), radius: 12, x: -4, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Card Deck: the cards side by side, paging one at a time, dealt like a deck as they go. The card
/// leaving to the left stays nearly where it was, sinking and dimming, and the next slides over it
/// onto the pile; the card coming in from the right lifts off the deck with a slight turn. Every bit
/// of it follows the finger's scroll and rests with it: nothing moves on its own.
private struct DeckStage: View {
    let items: [ShelfItem]
    let cardWidth: CGFloat
    let cardHeight: CGFloat
    let width: CGFloat
    var titleSize: CGFloat = 20
    let id: String
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private static let spacing: CGFloat = 14

    var body: some View {
        let step = cardWidth + Self.spacing
        ZStack(alignment: .top) {
            // The deck still to come: two card edges under the top card.
            if items.count > 1 {
                ForEach(0..<2, id: \.self) { depth in
                    let d = CGFloat(2 - depth)
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.primary.opacity(depth == 0 ? 0.09 : 0.16))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
                        .frame(width: cardWidth * (1 - 0.07 * d), height: cardHeight)
                        .offset(y: 11 * d)
                }
                .accessibilityHidden(true)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Self.spacing) {
                    ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                        DeckCard(item: item, width: cardWidth, height: cardHeight, titleSize: titleSize)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                let p = phase.value
                                let leaving = min(max(-p, 0), 1)   // 0…1 as it goes off to the left
                                let coming = min(max(p, 0), 1)     // 0…1 still to come, on the right
                                return content
                                    // Leaving: held back on the pile while the next card covers it.
                                    .offset(x: leaving * step * 0.86, y: leaving * 10 + coming * 14)
                                    .scaleEffect(1 - leaving * 0.1 - coming * 0.06, anchor: .bottom)
                                    .rotationEffect(.degrees(coming * 4 - leaving * 2), anchor: .bottom)
                                    .brightness(-leaving * 0.28)
                            }
                            .objectCard(item, id: id, onOpen: onOpen, onMenu: onMenu)
                            .prefetchingCovers(after: position, in: items, ahead: 2, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                    }
                }
                .scrollTargetLayout()
                .frame(height: cardHeight + 26, alignment: .top)
            }
            .contentMargins(.horizontal, (width - cardWidth) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
        .frame(height: cardHeight + 26, alignment: .top)
    }
}

/// Radio Dial: a tuning scale with a needle at the centre, in the theme's accent.
private struct DialScale: View {
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 8
            var x = size.width.truncatingRemainder(dividingBy: step) / 2
            var n = 0
            while x <= size.width {
                let tall = n % 5 == 0
                let h = tall ? size.height * 0.55 : size.height * 0.3
                context.fill(Path(CGRect(x: x - 0.5, y: size.height - h, width: 1, height: h)), with: .color(.primary.opacity(tall ? 0.45 : 0.25)))
                x += step; n += 1
            }
            let mid = size.width / 2
            context.fill(Path(CGRect(x: mid - 1, y: 0, width: 2, height: size.height)), with: .color(accent))
            var cap = Path()
            cap.move(to: CGPoint(x: mid - 6, y: 0)); cap.addLine(to: CGPoint(x: mid + 6, y: 0)); cap.addLine(to: CGPoint(x: mid, y: 8)); cap.closeSubpath()
            context.fill(cap, with: .color(accent))
        }
        .accessibilityHidden(true)
    }
}

/// Mixtape: a cassette, the cover as its label with the title on a white strip, reels in the window.
private struct Cassette: View {
    let item: ShelfItem
    let width: CGFloat
    var pixels = ArtworkSize.card

    var body: some View {
        let h = width * 0.64
        let shell = RoundedRectangle(cornerRadius: width * 0.05, style: .continuous)
        ZStack(alignment: .topLeading) {
            shell.fill(LinearGradient(colors: [Color(white: 0.24), Color(white: 0.13)], startPoint: .top, endPoint: .bottom))
            shell.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            // The label: the cover, a white strip with the title across its top.
            ObjectCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: width * 0.88, height: h * 0.56)
                .overlay(alignment: .top) {
                    Text(item.title)
                        .font(.system(size: max(10, width * 0.06), weight: .heavy))
                        .foregroundStyle(Color(white: 0.12))
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: h * 0.15, alignment: .leading)
                        .background(Color(white: 0.96))
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .offset(x: width * 0.06, y: h * 0.07)
            // The window and its two reels.
            HStack(spacing: width * 0.12) { reel; reel }
                .frame(width: width * 0.46, height: h * 0.2)
                .background(Color.black.opacity(0.65), in: Capsule())
                .offset(x: width * 0.27, y: h * 0.68)
            ForEach(0..<2, id: \.self) { i in
                Circle().fill(Color(white: 0.45)).frame(width: 4, height: 4)
                    .offset(x: i == 0 ? width * 0.03 : width * 0.97 - 4, y: h * 0.9)
            }
        }
        .frame(width: width, height: h)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 5)
    }

    private var reel: some View {
        ZStack {
            Circle().fill(Color(white: 0.92))
            Circle().fill(Color.black).frame(width: width * 0.04, height: width * 0.04)
        }
        .frame(width: width * 0.1, height: width * 0.1)
        .accessibilityHidden(true)
    }
}

/// Film Strip: one frame of film, the cover inset, sprocket holes above and below and a frame
/// number on the edge in the film's amber.
private struct FilmFrame: View {
    let item: ShelfItem
    let width: CGFloat
    let height: CGFloat
    let number: Int
    var pixels = ArtworkSize.card

    static let band: CGFloat = 22
    static let amber = Color(red: 0.96, green: 0.68, blue: 0.25)

    var body: some View {
        VStack(spacing: 0) {
            sprockets(numbered: true)
            ObjectCover(url: item.thumbnailUrl, pixels: pixels)
                .frame(width: width - 10, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 2))
            sprockets(numbered: false)
        }
        .frame(width: width)
        .background(Color(white: 0.06))
    }

    private func sprockets(numbered: Bool) -> some View {
        ZStack(alignment: .leading) {
            HStack(spacing: 0) {
                ForEach(0..<max(1, Int(width / 16)), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1.5).fill(Color(white: 0.85)).frame(width: 7, height: 9).frame(maxWidth: .infinity)
                }
            }
            if numbered {
                Text("\(number) ▸").font(.system(size: 8, weight: .bold).monospaced()).foregroundStyle(Self.amber)
                    .padding(.horizontal, 3).background(Color(white: 0.06)).offset(x: 6)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: width, height: Self.band)
    }
}

/// Bookshelf: a spine, the cover cropped to it under a dark wash, the title running up it.
private struct Spine: View {
    let item: ShelfItem
    let height: CGFloat
    let position: Int

    static let width: CGFloat = 46

    var body: some View {
        let w = Self.width + CGFloat(position % 3) * 6
        ObjectCover(url: item.thumbnailUrl, pixels: ArtworkSize.row)
            .frame(width: w, height: height - CGFloat(position % 4) * 10)
            .overlay(LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.25), .black.opacity(0.6)], startPoint: .leading, endPoint: .trailing))
            .overlay {
                Text(item.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(width: height - 24)
                    .rotationEffect(.degrees(-90))
                    .frame(width: w, height: height)
            }
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.35)).frame(height: 2).padding(.top, 10) }
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 2, x: 2)
    }
}

/// Bookshelf: the board the books stand on.
private struct ShelfBoard: View {
    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [Color(red: 0.45, green: 0.31, blue: 0.2), Color(red: 0.3, green: 0.2, blue: 0.13)], startPoint: .top, endPoint: .bottom))
            .frame(height: 10)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 5)
            .accessibilityHidden(true)
    }
}

/// Ticket Stubs: the ticket's outline, notched at the perforation top and bottom.
private struct TicketShape: Shape {
    var tear: CGFloat = 0.74

    func path(in rect: CGRect) -> Path {
        let x = rect.minX + rect.width * tear
        let r: CGFloat = 9
        let body = Path(roundedRect: rect, cornerRadius: 14, style: .continuous).cgPath
        let notches = CGMutablePath()
        notches.addEllipse(in: CGRect(x: x - r, y: rect.minY - r, width: r * 2, height: r * 2))
        notches.addEllipse(in: CGRect(x: x - r, y: rect.maxY - r, width: r * 2, height: r * 2))
        return Path(body.subtracting(notches))
    }
}

/// Ticket Stubs: one ticket, the cover and the release on the left, the numbered stub on the right.
private struct Ticket: View {
    let item: ShelfItem
    let width: CGFloat
    let number: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let h: CGFloat = 112
        let tear: CGFloat = 0.74
        HStack(spacing: 0) {
            HStack(spacing: 12) {
                ObjectCover(url: item.thumbnailUrl, pixels: ArtworkSize.row)
                    .frame(width: h - 28, height: h - 28)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("ADMIT ONE").eyebrowFont(9).tracking(1.4).foregroundStyle(theme.accentColor)
                    Text(item.title).font(.subheadline.weight(.bold)).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                    if !sub.isEmpty { Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .frame(width: width * tear, height: h)
            // The perforation.
            Path { p in p.move(to: CGPoint(x: 0, y: 12)); p.addLine(to: CGPoint(x: 0, y: h - 12)) }
                .stroke(Color.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                .frame(width: 1, height: h)
                .accessibilityHidden(true)
            VStack(spacing: 2) {
                Text("No.").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Text(String(format: "%03d", number)).font(.system(size: 20, weight: .heavy).monospaced()).foregroundStyle(theme.accentColor)
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        }
        .frame(width: width, height: h)
        .background(TicketShape(tear: tear).fill(theme.accentColor.opacity(0.14)))
        .background(TicketShape(tear: tear).fill(.background.opacity(0.6)))
        .overlay(TicketShape(tear: tear).stroke(theme.accentColor.opacity(0.35), lineWidth: 1))
        .contentShape(TicketShape(tear: tear))
    }
}

// MARK: - Headings

struct ObjectShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let title = ShelfLocalization.title(shelf.title)
        let subtitle = shelf.subtitle.isEmpty ? nil : ShelfLocalization.subtitle(shelf.subtitle)
        Group {
            switch style {
            case .galleryWall:
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Room \(index + 1)", color: theme.accentColor)
                    Text(title).displayFont(22, weight: .semibold).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).italic().foregroundStyle(.secondary) }
                }
            case .recordCrate:
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "LP %02d", index + 1)).font(.caption.monospaced().weight(.bold)).foregroundStyle(theme.accentColor)
                        .accessibilityHidden(true)
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                }
            case .cardDeck:
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text("\(shelf.items.count) cards").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                }
            case .polaroidWall:
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(handwritten(24, relativeTo: .title2)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
            case .radioDial:
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "CH %02d", index + 1)).font(.caption.monospaced().weight(.bold)).foregroundStyle(theme.accentColor)
                        .accessibilityHidden(true)
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                }
            case .mixtape:
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(index.isMultiple(of: 2) ? "Side A" : "Side B", color: theme.accentColor)
                    Text(title).font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
                }
            case .filmStrip:
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "REEL %02d", index + 1)).font(.caption.monospaced().weight(.bold)).foregroundStyle(FilmFrame.amber)
                        .accessibilityHidden(true)
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                }
            case .bookshelf:
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Shelf \(index + 1)", color: theme.accentColor)
                    Text(title).displayFont(21, weight: .semibold).accessibilityAddTraits(.isHeader)
                }
            case .ticketStubs:
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Set \(index + 1)", color: theme.accentColor)
                    Text(title).font(.title3.weight(.heavy)).accessibilityAddTraits(.isHeader)
                }
            default: // Timeline: a stop on the rail.
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("Stop \(index + 1)", color: theme.accentColor)
                    Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.leading, ObjectMetrics.railInset)
                .overlay(alignment: .topLeading) { RailStop(hollow: false).padding(.top, 2) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }
}

private enum ObjectMetrics {
    /// Timeline: how far the content sits in from the gutter, right of the rail.
    static let railInset: CGFloat = 26
    /// Timeline: the rail's centre, from the gutter.
    static let railX: CGFloat = 6
}

/// Timeline: the dot that marks a stop on the rail.
private struct RailStop: View {
    let hollow: Bool
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        Circle()
            .fill(hollow ? Color.clear : theme.accentColor)
            .overlay(Circle().strokeBorder(theme.accentColor, lineWidth: 2.5))
            .frame(width: 13, height: 13)
            .offset(x: ObjectMetrics.railX - 6.5)
            .accessibilityHidden(true)
    }
}

/// Timeline: the rail running down the leading edge behind a shelf.
private struct Rail: View {
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.accentColor.opacity(0.35))
            .frame(width: 2)
            .padding(.leading, BrowseMetrics.gutter + ObjectMetrics.railX - 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Shelf rows

struct ObjectShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ObjectShelfHeader(style: style, shelf: shelf, index: index)
            ObjectRun(style: style, items: shelf.items, width: width, onOpen: onOpen, onMenu: onMenu)
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
        .background(alignment: .leading) { if style == .timeline { Rail() } }
    }
}

/// The sideways run of a shelf in an object layout (also the rest of a hero's shelf).
private struct ObjectRun: View {
    let style: HomeStyle
    let items: [ShelfItem]
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?
    @Environment(\.appearanceTheme) private var theme

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }

    var body: some View {
        switch style {
        case .galleryWall:
            sideways(spacing: 18, alignment: .top) { position, item in
                let size = [CGSize(width: 124, height: 156), CGSize(width: 140, height: 140), CGSize(width: 176, height: 128)][position % 3]
                FramedPiece(item: item, width: size.width, height: size.height)
            }
        case .recordCrate:
            sideways(spacing: 14) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    Sleeve(item: item, side: 118)
                    Caption(item: item, width: 118)
                }
            }
        case .cardDeck:
            DeckStage(items: items, cardWidth: inner * 0.84, cardHeight: inner * 0.6, width: width, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
        case .polaroidWall:
            sideways(spacing: 16) { position, item in
                Polaroid(item: item, width: 138, tilt: Polaroid.tilt(position))
                    .padding(.vertical, 10)
            }
        case .radioDial:
            sideways(spacing: 12) { position, item in
                VStack(alignment: .leading, spacing: 8) {
                    ObjectCover(url: item.thumbnailUrl).frame(width: 108, height: 108)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            Text("\(position + 1)").font(.caption.monospaced().weight(.bold)).foregroundStyle(.white)
                                .frame(minWidth: 22, minHeight: 22)
                                .background(theme.accentColor, in: Capsule())
                                .padding(6)
                                .accessibilityHidden(true)
                        }
                    Caption(item: item, width: 108)
                }
            }
        case .mixtape:
            sideways(spacing: 16) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    Cassette(item: item, width: 176)
                    Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        .frame(width: 176, alignment: .leading)
                }
            }
        case .filmStrip:
            sideways(spacing: 0) { position, item in
                VStack(alignment: .leading, spacing: 8) {
                    FilmFrame(item: item, width: 148, height: 132, number: position + 1)
                    Caption(item: item, width: 140).padding(.leading, 6)
                }
            }
        case .bookshelf:
            VStack(spacing: 0) {
                sideways(spacing: 3, alignment: .bottom) { position, item in
                    if position % 4 == 0 {
                        ObjectCover(url: item.thumbnailUrl).frame(width: 128, height: 172)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                            .shadow(color: .black.opacity(0.35), radius: 4, x: 3)
                            .padding(.horizontal, 6)
                    } else {
                        Spine(item: item, height: 172, position: position)
                    }
                }
                ShelfBoard()
            }
        case .ticketStubs:
            sideways(spacing: 14) { position, item in
                Ticket(item: item, width: 286, number: position + 1)
            }
        default: // Timeline
            sideways(spacing: 12, leading: BrowseMetrics.gutter + ObjectMetrics.railInset) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    ObjectCover(url: item.thumbnailUrl).frame(width: 124, height: 124)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Caption(item: item, width: 124)
                }
            }
        }
    }

    private func sideways<Card: View>(spacing: CGFloat, alignment: VerticalAlignment = .top, leading: CGFloat = BrowseMetrics.gutter,
                                      @ViewBuilder card: @escaping (Int, ShelfItem) -> Card) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: alignment, spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                    card(position, item)
                        .objectCard(item, id: "shelfCard", onOpen: onOpen, onMenu: onMenu)
                        .prefetchingCovers(after: position, in: items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.leading, leading)
            .padding(.trailing, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

// MARK: - Heroes

/// The first shelf of an object layout.
struct ObjectHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(\.appearanceTheme) private var theme
    @State private var centred: Int?

    private var inner: CGFloat { width - BrowseMetrics.gutter * 2 }
    private var items: [ShelfItem] { shelf.items }
    private var title: String { ShelfLocalization.title(shelf.title) }

    var body: some View {
        Group {
            switch style {
            case .galleryWall: gallery
            case .recordCrate: crate
            case .cardDeck: deck
            case .polaroidWall: polaroids
            case .radioDial: dial
            case .mixtape: tape
            case .filmStrip: film
            case .bookshelf: books
            case .ticketStubs: tickets
            default: timeline
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func rest(after count: Int) -> some View {
        Group {
            if items.count > count {
                ObjectRun(style: style, items: Array(items.dropFirst(count)), width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    // An exhibition: one large piece and two smaller beside it, then the rest of the room.
    private var gallery: some View {
        let gap: CGFloat = 16
        let big = (inner - gap) * 0.6
        let small = inner - gap - big
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow("Now showing", color: theme.accentColor)
                Text(title).displayFont(30, weight: .semibold).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            HStack(alignment: .top, spacing: gap) {
                FramedPiece(item: items[0], width: big, height: big * 1.25, pixels: ArtworkSize.header)
                    .objectCard(items[0], id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(Array(items.dropFirst().prefix(2).enumerated()), id: \.offset) { _, item in
                        FramedPiece(item: item, width: small, height: small * 0.92)
                            .objectCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            rest(after: 3)
        }
    }

    // Now spinning: one large sleeve, the disc out, then the rest of the crate.
    private var crate: some View {
        let side = inner * 0.68
        let first = items[0]
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow("Now spinning", color: theme.accentColor)
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            VStack(alignment: .leading, spacing: 10) {
                Sleeve(item: first, side: side, pixels: ArtworkSize.header)
                VStack(alignment: .leading, spacing: 2) {
                    Text(first.title).font(.headline).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .contentShape(Rectangle())
            .objectCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            rest(after: 1)
        }
    }

    // The whole shelf as one large deck.
    private var deck: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(items.count) cards").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            DeckStage(items: items, cardWidth: inner, cardHeight: inner * 1.08, width: width, titleSize: 26, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
        }
    }

    // Three instant photos scattered on the wall, then the rest in a row.
    private var polaroids: some View {
        let front = inner * 0.6
        let back = inner * 0.46
        let height = front * 1.2 + 36
        let tilts: [Double] = [-8, 7, -2]
        let offsets: [CGSize] = [CGSize(width: -inner * 0.24, height: 18), CGSize(width: inner * 0.24, height: 26), .zero]
        let sizes: [CGFloat] = [back, back, front]
        let order = items.count >= 3 ? [1, 2, 0] : Array(items.indices.reversed())
        return VStack(alignment: .leading, spacing: 10) {
            Text(title).font(handwritten(30, relativeTo: .title)).accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrowseMetrics.gutter)
            ZStack(alignment: .top) {
                ForEach(Array(order.enumerated()), id: \.offset) { slot, index in
                    let s = items.count >= 3 ? slot : 2
                    Polaroid(item: items[index], width: sizes[s], tilt: tilts[s], pixels: ArtworkSize.header)
                        .objectCard(items[index], id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .offset(offsets[s])
                }
            }
            .frame(width: width, height: height)
            rest(after: 3)
        }
    }

    // The tuning stage: the cover under the needle large, its neighbours smaller to each side;
    // the scale and needle stay put while the covers pass under them.
    private var dial: some View {
        let side = min(inner * 0.58, 250)
        let current = items.indices.contains(centred ?? 0) ? items[centred ?? 0] : items[0]
        return VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("ON AIR").font(.caption.monospaced().weight(.bold)).foregroundStyle(theme.accentColor).accessibilityHidden(true)
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: -side * 0.1) {
                    ForEach(Array(items.enumerated()), id: \.offset) { position, item in
                        ObjectCover(url: item.thumbnailUrl, pixels: ArtworkSize.header)
                            .frame(width: side, height: side)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(1 - min(abs(phase.value), 1) * 0.4)
                                    .opacity(1 - min(abs(phase.value), 1) * 0.45)
                            }
                            .zIndex(position == (centred ?? 0) ? 1 : 0)
                            .objectCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                            .id(position)
                            .prefetchingCovers(after: position, in: items, ahead: 3, pixels: ArtworkSize.header) { [$0.thumbnailUrl] }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (width - side) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $centred)
            .frame(height: side)
            DialScale(accent: theme.accentColor)
                .frame(height: 30)
                .padding(.horizontal, BrowseMetrics.gutter)
            VStack(spacing: 3) {
                Text(current.title).font(.headline).lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(current.subtitle)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .accessibilityHidden(true)
        }
    }

    // In the deck: one large cassette, then the rest of the tapes.
    private var tape: some View {
        let first = items[0]
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow("In the deck · Side A", color: theme.accentColor)
                Text(title).font(.title2.weight(.heavy)).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            VStack(alignment: .leading, spacing: 8) {
                Cassette(item: first, width: inner, pixels: ArtworkSize.header)
                let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .contentShape(Rectangle())
            .objectCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            rest(after: 1)
        }
    }

    // A feature frame across the page on its own strip, then the rest of the reel.
    private var film: some View {
        let first = items[0]
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("FEATURE").font(.caption.monospaced().weight(.bold)).foregroundStyle(FilmFrame.amber).accessibilityHidden(true)
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            VStack(alignment: .leading, spacing: 10) {
                FilmFrame(item: first, width: width, height: width * 0.56, number: 1, pixels: ArtworkSize.header)
                VStack(alignment: .leading, spacing: 2) {
                    Text(first.title).font(.headline).lineLimit(2)
                    let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .contentShape(Rectangle())
            .objectCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            if items.count > 1 {
                ObjectRun(style: style, items: Array(items.dropFirst()), width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    // One cover facing out, large, with the next titles as spines beside it on the board.
    private var books: some View {
        let first = items[0]
        let tall = inner * 0.62
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow("Staff pick", color: theme.accentColor)
                Text(title).displayFont(28, weight: .semibold).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 3) {
                    ObjectCover(url: first.thumbnailUrl, pixels: ArtworkSize.header).frame(width: tall * 0.78, height: tall)
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .shadow(color: .black.opacity(0.4), radius: 6, x: 4)
                        .objectCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                        .padding(.trailing, 8)
                    ForEach(Array(items.dropFirst().prefix(5).enumerated()), id: \.offset) { position, item in
                        Spine(item: item, height: tall * 0.9, position: position + 1)
                            .objectCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, BrowseMetrics.gutter)
                .frame(height: tall, alignment: .bottom)
                .clipped()
                ShelfBoard()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(first.title).font(.headline).lineLimit(2)
                let sub = ShelfLocalization.cardSubtitle(first.subtitle)
                if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            .accessibilityHidden(true)
            if items.count > 6 {
                ObjectRun(style: style, items: Array(items.dropFirst(6)), width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    // Tonight: the first three as full-width tickets, then the rest of the set.
    private var tickets: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow("Tonight", color: theme.accentColor)
                Text(title).font(.title2.weight(.heavy)).accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrowseMetrics.gutter)
            ForEach(Array(items.prefix(3).enumerated()), id: \.offset) { position, item in
                Ticket(item: item, width: inner, number: position + 1)
                    .objectCard(item, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
                    .padding(.horizontal, BrowseMetrics.gutter)
            }
            if items.count > 3 {
                ObjectRun(style: style, items: Array(items.dropFirst(3)), width: width, onOpen: onOpen, onMenu: onMenu)
                    .padding(.top, 4)
            }
        }
    }

    // Now: the rail starts here with a hollow stop, a wide card, then the rest of the shelf.
    private var timeline: some View {
        let first = items[0]
        let cardWidth = inner - ObjectMetrics.railInset
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow("Now · \(Date.now.formatted(date: .omitted, time: .shortened))", color: theme.accentColor)
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            }
            .padding(.leading, ObjectMetrics.railInset)
            .overlay(alignment: .topLeading) { RailStop(hollow: true).padding(.top, 2) }
            .padding(.horizontal, BrowseMetrics.gutter)
            DeckCard(item: first, width: cardWidth, height: cardWidth * 0.62, titleSize: 22)
                .padding(.leading, BrowseMetrics.gutter + ObjectMetrics.railInset)
                .objectCard(first, id: "heroCard", onOpen: onOpen, onMenu: onMenu)
            rest(after: 1)
        }
        .background(alignment: .leading) { Rail().padding(.top, 16) }
    }
}
