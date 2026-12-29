import VeloraCore
import SwiftUI

// Reel: a tall hero that wipes from the song you're playing to each Top Pick, then rounded shelves
// (label over title, 22-point cards, three song rows to a page, ranked numbers on the charts).
// Everything arrives soft: text and shelves blur in as they settle, the hero blurs away as you
// scroll past it, and the outgoing card goes out of focus under the wipe.

extension HomeStyle {
    var isReel: Bool { self == .reel }
}

extension EnvironmentValues {
    /// Reel's hero, built by the Home screen (it owns the picks and the player).
    @Entry var homeReelHero: AnyView?
    /// The mood chips, which Reel sets under its hero.
    @Entry var homeReelChips: AnyView?
    /// The Top Picks row a look chosen from the hero's button puts under the hero.
    @Entry var homeReelPicks: AnyView?
}

// MARK: - Blur in

/// A section's entrance as the page scrolls vertically.
struct ReelAppear: ViewModifier {
    let key: String
    /// A shelf of covers: the Mixed style zooms these and fades the song lists up.
    var covers = false
    @Environment(\.homeScrollAnimates) private var animates
    @AppStorage(HomeAnimKeys.enabled) private var enabled = true
    @AppStorage(HomeAnimKeys.vertical) private var styleRaw = VerticalScrollStyle.fadeUp.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private var style: VerticalScrollStyle {
        let chosen = VerticalScrollStyle(rawValue: styleRaw) ?? .fadeUp
        return chosen == .mixed ? (covers ? .zoomIn : .fadeUp) : chosen
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        let s = style
        if s == .none || !animates || !enabled || reduceMotion || PowerState.shared.reduced {
            content
        } else if s.isScrollDriven {
            content.scrollTransition(.interactive, axis: .vertical) { view, phase in s.look(phase.value, phase.isIdentity).apply(view) }
        } else {
            let done = shown
            content
                .opacity(done ? 1 : 0)
                .scaleEffect(done ? 1 : s.scale, anchor: .bottom)
                .rotation3DEffect(.degrees(done ? 0 : s.rotateX), axis: (1, 0, 0), anchor: .bottom, perspective: 0.6)
                .rotation3DEffect(.degrees(done ? 0 : s.rotateY), axis: (0, 1, 0), perspective: 0.6)
                .blur(radius: done ? 0 : s.blur)
                .offset(x: done ? 0 : s.dx, y: done ? 0 : s.dy)
                .onAppear { withAnimation(s.animation) { shown = true } }
                // Off-screen it resets at once, so it plays again when it returns.
                .onDisappear { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { shown = false } }
        }
    }
}

extension View {
    func reelAppear(_ key: String, covers: Bool = false) -> some View { modifier(ReelAppear(key: key, covers: covers)) }
}

// MARK: - Hero

/// One line of a card's long-press menu.
struct ReelMenuItem: Identifiable {
    let title: String
    let symbol: String
    let run: () -> Void
    var id: String { title }
}

struct ReelEntry: Identifiable {
    let id: String
    let eyebrow: String
    let title: String
    let subtitle: String
    let image: String?
    let action: String
    let onTap: () -> Void
    /// The artist a card is there for: its eyebrow then reads "Because you listen to <artist>", as in Mochy.
    var because: String? = nil
    /// The words before that artist: "Because you listen to", "More from", "Inspired by".
    var lead = "Because you listen to"
    /// The year of a rewrap card (Mochy's "Your yearly rewrap"): the card draws that year huge with these covers fanned beside it.
    var rewrapYear: String? = nil
    /// The Random plays card: the hero draws the rolling reel of covers, not a picture.
    var isRoll = false
    var covers: [String] = []
    /// What a long press on the card offers; none, no menu.
    var menu: [ReelMenuItem] = []
}

/// The incoming card's window: its left edge sweeps across, bowed out in the middle while it moves.
struct ReelWipe: Shape {
    var left: CGFloat
    var bow: CGFloat
    /// Wiping in from the left (the previous card): the window is everything left of `left`.
    var fromLeft = false

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(left, bow) }
        set { left = newValue.first; bow = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if fromLeft {
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: left, y: 0))
            path.addQuadCurve(to: CGPoint(x: left, y: rect.height), control: CGPoint(x: left + bow * 2, y: rect.height / 2))
            path.addLine(to: CGPoint(x: 0, y: rect.height))
            path.closeSubpath()
            return path
        }
        path.move(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: left, y: 0))
        path.addQuadCurve(to: CGPoint(x: left, y: rect.height), control: CGPoint(x: left - bow * 2, y: rect.height / 2))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

/// How the Reel hero turns from one card to the next: the new card slides in and overshoots a little before it settles.
enum ReelTurn {
    static let animation: Animation = .easeInOut(duration: 1.6)

    /// A spring's overshoot, as a curve on the turn's progress (0...1): it runs past 1 and settles back.
    static func overshoot(_ t: CGFloat) -> CGFloat {
        let c1: CGFloat = 0.9, c3 = c1 + 1
        return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
    }
}

struct ReelHero: View {
    let entries: [ReelEntry]
    let width: CGFloat
    /// Runs up under the bar to the top of the screen (the Reel layout's Home); off, it sits in the page as a rounded card.
    var bleeds = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// A long run of pages, started in the middle, so the hero turns on in both directions (as Android's pager does).
    private static let pages = 4000
    private static let start = 2000
    /// The page the pager rests on.
    @State private var page: Int? = ReelHero.start
    /// Where the pager is right now, in pages: the fraction is how far the next card has wiped in.
    @State private var position = CGFloat(ReelHero.start)
    @State private var dragging = false
    @State private var entered = false
    /// The bar above the page: the hero runs up under it, so it's this much taller.
    private var topInset: CGFloat {
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow
        return bleeds ? (window?.safeAreaInsets.top ?? 59) + 54 : 0
    }


    private func entry(_ page: Int) -> ReelEntry { entries[((page % entries.count) + entries.count) % entries.count] }

    var body: some View {
        let count = entries.count
        let pageW = max(width, 1)
        let height = 540 + topInset
        let base = Int(floor(position))
        let p = min(max(position - CGFloat(base), 0), 1)
        let nearest = Int(position.rounded())
        let index = ((nearest % count) + count) % count
        let here = entry(base)
        let other = entry(base + 1)
        let size = CGSize(width: pageW, height: height)
        let hereView = slide(here, size: size, textBlur: 18 * p, shift: -p * pageW * 0.12)
        let core = ZStack(alignment: .bottomLeading) {
            if count > 1 {
                layers(p: p, w: pageW, h: height, here: hereView,
                       other: slide(other, size: size, textBlur: 18 * (1 - p), shift: 0))
            } else {
                hereView
            }
        }
        .frame(width: pageW, height: height)
        .drawingGroup()
        // The foot dissolves into the page on every card, so none ends on a hard edge (the rewrap card did).
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.87),
                                     .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        ZStack(alignment: .bottomLeading) {
            core
            pill(entry(nearest), offset: position - CGFloat(nearest))
                .padding(18)
            if count > 1 { dots(count, index: index).frame(maxWidth: .infinity, alignment: .trailing).padding(22) }
            // The pager itself: it only gives the swipe its feel (following the finger, flinging, settling on a page);
            // the cards above are drawn from where it is.
            if count > 1, #available(iOS 18.0, *) { pager(pageW: pageW, height: height) }
            // Above the pager so a tap reaches it: the swipe layer would take it otherwise.
            if bleeds {
                ReelLookButton()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 16)
                    .padding(.bottom, 70)
            }
        }
        .frame(width: pageW, height: height)
        // The hero reaches up under the bar to the top of the screen.
        .padding(.top, -topInset)
        // Edge to edge, like the Android hero: no card edge; the foot fades into the page.
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: bleeds ? 0 : 28, bottomLeadingRadius: bleeds ? 0 : 28, bottomTrailingRadius: bleeds ? 0 : 28, topTrailingRadius: bleeds ? 0 : 28, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { entry(nearest).onTap() }
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            ForEach(entry(nearest).menu) { item in
                Button(item.title, systemImage: item.symbol, action: item.run)
            }
        }
        // Turning only while the app is up: the task is cancelled when it goes inactive (lock screen, app
        // switcher) and starts a fresh wait when it returns, so it never catches up on turns it missed.
        .task(id: scenePhase == .active) { if scenePhase == .active { await autoAdvance() } }
        // Past the hero: it drifts at a third of the scroll and goes soft.
        .visualEffect { content, proxy in
            let y = proxy.frame(in: .scrollView).minY
            let away = max(-y, 0)
            return content
                .offset(y: away * 0.35)
                .blur(radius: min(away / 14, 30))
                .opacity(1 - min(away / 900, 0.5))
        }
        // The hero blurs in the first time it's drawn.
        .blur(radius: entered || reduceMotion ? 0 : 20)
        .opacity(entered || reduceMotion ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.75)) { entered = true } }
        .padding(.bottom, 22)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.reelHero")
    }

    /// The two cards: the old one settles back a little as the new one slides in, overshooting before it rests.
    @ViewBuilder
    private func layers<A: View, B: View>(p: CGFloat, w: CGFloat, h: CGFloat, here: A, other: B) -> some View {
        here.scaleEffect(1 - 0.06 * p)
        other.offset(x: (1 - ReelTurn.overshoot(p)) * w)
    }

    @available(iOS 18.0, *)
    private func pager(pageW: CGFloat, height: CGFloat) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(0..<Self.pages, id: \.self) { i in
                    Color.clear.frame(width: pageW, height: height).id(i)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x / max(pageW, 1) } action: { _, new in
            position = new
        }
        .onScrollPhaseChange { _, phase in dragging = phase == .interacting }
        .frame(width: pageW, height: height)
    }

    @ViewBuilder
    private func slide(_ entry: ReelEntry, size: CGSize, textBlur: CGFloat, shift: CGFloat) -> some View {
        if let year = entry.rewrapYear {
            rewrapSlide(entry, year: year, size: size, textBlur: textBlur, shift: shift)
        } else if entry.isRoll {
            rollSlide(entry, size: size, textBlur: textBlur)
        } else {
            artSlide(entry, size: size, textBlur: textBlur, shift: shift)
        }
    }

    /// Random plays: the same reel of covers as the Top Picks card, filling the hero. It rolls when the card is tapped.
    private func rollSlide(_ entry: ReelEntry, size: CGSize, textBlur: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            RandomPlayCardArt(width: size.width * 0.9, covers: entry.covers, labelled: false,
                              lift: -(size.height / 2 - (topInset + size.width * 0.42)))
            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.eyebrow.uppercased()).font(Font.inter(12, .semibold, relativeTo: .caption)).tracking(1.6).foregroundStyle(.white.opacity(0.7))
                Text(entry.title).font(Font.inter(30, .semibold, relativeTo: .largeTitle)).tracking(-1).lineLimit(2)
                Color.clear.frame(height: 52)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22).padding(.bottom, 14)
            .blur(radius: textBlur)
            .offset(y: textBlur * 1.6)
            .opacity(1 - Double(textBlur) / 30)
        }
        .frame(width: size.width, height: size.height, alignment: .bottomLeading)
        .clipped()
    }

    /// The yearly rewrap card: the year's last two digits huge and faint, the year's top covers fanned over it.
    private func rewrapSlide(_ entry: ReelEntry, year: String, size: CGSize, textBlur: CGFloat, shift: CGFloat) -> some View {
        let digits = String(year.suffix(2))
        let covers = Array(entry.covers.prefix(4))
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(red: 0.55, green: 0.38, blue: 0.24), Color(red: 0.16, green: 0.12, blue: 0.1), .black],
                           startPoint: .top, endPoint: .bottom)
            Text(digits)
                .font(.system(size: size.width * 0.76, weight: .bold))
                .tracking(-size.width * 0.03)
                .foregroundStyle(.white.opacity(0.28))
                .minimumScaleFactor(0.5).lineLimit(1)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .offset(x: -size.width * 0.04 + shift * 0.5, y: topInset + size.width * 0.07)
            // The covers cascade down and to the left from the right edge, each one lower than the last and
            // the front one the biggest read, as on Mochy's rewrap card; the back ones peek in from the edge.
            ZStack(alignment: .topLeading) {
                ForEach(Array(covers.enumerated().reversed()), id: \.offset) { k, url in
                    let step = CGFloat(3 - k)
                    ArtworkImage(url, pixels: ArtworkSize.card, cornerRadius: size.width * 0.075)
                        .frame(width: size.width * 0.62, height: size.width * 0.62)
                        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                        .offset(x: size.width * (0.99 - 0.175 * step) + shift,
                                y: topInset + size.width * (0.12 + 0.15 * step))
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).font(Font.inter(30, .semibold, relativeTo: .largeTitle)).tracking(-1).lineLimit(2)
                Color.clear.frame(height: 52)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22).padding(.bottom, 14)
            .blur(radius: textBlur)
            .offset(y: textBlur * 1.6)
            .opacity(1 - Double(textBlur) / 30)
        }
        .frame(width: size.width, height: size.height, alignment: .bottomLeading)
        .clipped()
    }

    private func artSlide(_ entry: ReelEntry, size: CGSize, textBlur: CGFloat, shift: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            ZStack(alignment: .bottomLeading) {
            Color(white: 0.1)
            // Stations and moods have no picture: their glowing colour fills the card instead.
            ZStack(alignment: .top) {
                if entry.image != nil {
                    // Mochy keeps the whole cover in view (faces stay in the frame) and lets a soft copy of it fill the rest.
                    ArtworkImage(entry.image, pixels: ArtworkSize.header, cornerRadius: 0).scaledToFill()
                        .frame(width: size.width, height: size.height).clipped()
                        .blur(radius: 40).scaleEffect(1.3)
                    ArtworkImage(entry.image, pixels: ArtworkSize.header, cornerRadius: 0).scaledToFill()
                        .frame(width: size.width, height: size.width).clipped()
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                        .offset(y: topInset * 1.05)
                } else {
                    PrismFluid(title: entry.title).frame(width: size.width, height: size.height).clipped().scaleEffect(1.15)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .offset(x: shift)
            .overlay { bands(entry, size: size, shift: shift) }
            // Mochy's long, eased fade: black gathers slowly from the middle of the card, so there is no band where the cover ends.
            LinearGradient(stops: Self.easedBlack(from: 0.42, steps: 24), startPoint: .top, endPoint: .bottom)
            }
            // Full-bleed, the art melts into the page at the foot (no card edge, as in Mochy); the text stays sharp.
            .mask(LinearGradient(stops: bleeds ? [.init(color: .black, location: 0), .init(color: .black, location: 0.8), .init(color: .clear, location: 1)]
                                                : [.init(color: .black, location: 0), .init(color: .black, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            VStack(alignment: .leading, spacing: 4) {
                if let artist = entry.because {
                    (Text(entry.lead + " ").foregroundStyle(.white.opacity(0.7)) + Text(artist).foregroundStyle(.white))
                        .font(Font.inter(16, .semibold, relativeTo: .callout)).tracking(-0.4).lineLimit(1)
                } else {
                    Text(entry.eyebrow.uppercased()).font(Font.inter(12, .bold, relativeTo: .caption)).tracking(1.4).opacity(0.8)
                }
                Text(entry.title).font(Font.inter(34, .bold, relativeTo: .largeTitle)).tracking(-1.2).lineLimit(2)
                if !entry.subtitle.isEmpty { Text(entry.subtitle).font(Font.inter(15, .regular, relativeTo: .subheadline)).opacity(0.75).lineLimit(1) }
                Color.clear.frame(height: 52)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22).padding(.bottom, 14)
            .blur(radius: textBlur)
            .offset(y: textBlur * 1.6)
            .frame(width: size.width, alignment: .leading)
            .opacity(1 - Double(textBlur) / 30)
        }
        .frame(width: size.width, height: size.height, alignment: .bottomLeading)
        .clipped()
    }

    /// Mochy's progressive blur: the art drawn again out of focus, strongest behind the bar at the top and
    /// behind the title and button at the foot, fading to sharp toward the middle.
    /// A black shade whose strength follows a smooth curve over many stops (a few stops read as an edge).
    private static func easedBlack(from start: CGFloat, steps: Int) -> [Gradient.Stop] {
        (0...steps).map { index in
            let t = CGFloat(index) / CGFloat(steps)
            let u = max(0, (t - start) / (1 - start))
            return .init(color: .black.opacity(Double(u * u * (3 - 2 * u))), location: t)
        }
    }

    private func bands(_ entry: ReelEntry, size: CGSize, shift: CGFloat) -> some View {
        let art = Group {
            if entry.image != nil {
                ArtworkImage(entry.image, pixels: ArtworkSize.header, cornerRadius: 0).scaledToFill()
            } else {
                PrismFluid(title: entry.title)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .blur(radius: 26)
        return ZStack {
            art.mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.7), location: 0.07),
                                            .init(color: .clear, location: 0.2)], startPoint: .top, endPoint: .bottom))
            art.mask(LinearGradient(stops: [.init(color: .clear, location: 0.58), .init(color: .black.opacity(0.8), location: 0.82),
                                            .init(color: .black, location: 1)], startPoint: .top, endPoint: .bottom))
        }
        .allowsHitTesting(false)
    }

    private func pill(_ entry: ReelEntry, offset: CGFloat) -> some View {
        Label(entry.action, systemImage: entry.action == "Pause" ? "pause.fill" : entry.action == "View" ? "arrow.right" : "play.fill")
            .font(Font.inter(15, .bold, relativeTo: .subheadline)).foregroundStyle(.black)
            .padding(.horizontal, 20).frame(height: 40)
            .background(Capsule().fill(.white.opacity(0.78)))
            .offset(x: offset * 14)
            .opacity(1 - Double(abs(offset)) * 0.6)
            .accessibilityHidden(true)
    }

    private func dots(_ count: Int, index: Int) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(.white.opacity(i == index ? 0.95 : 0.4))
                    .frame(width: i == index ? 16 : 6, height: 6)
            }
        }
        .animation(Motion.ease, value: index)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, -8)
        .rotationEffect(.degrees(0))
        .accessibilityHidden(true)
    }

    private func autoAdvance() async {
        guard entries.count > 1, !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5.5))
            // Only from rest: never under a finger or mid-turn.
            guard !Task.isCancelled, !dragging, abs(position - position.rounded()) < 0.002 else { continue }
            // Not while Random plays is rolling: the hero waits for it to land and play, then turns on a later beat.
            guard RandomRoll.shared.phase == .idle else { continue }
            withAnimation(ReelTurn.animation) { page = (page ?? Self.start) + 1 }
            try? await Task.sleep(for: .milliseconds(1200))
        }
    }
}

// MARK: - Shelves

struct ReelShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var ranked: Bool {
        let t = shelf.title.lowercased()
        return t.contains("most played") || t.contains("top songs") || t.contains("your top") || t.contains("charts")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if shelf.isMostlySongs { songPages } else { cards }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
        .reelAppear("reel.shelf.\(shelf.title)", covers: !shelf.isMostlySongs)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(shelf.isMostlySongs ? "Songs" : "Music").font(.inter(12, .medium, relativeTo: .caption)).foregroundStyle(.secondary)
            Text(ShelfLocalization.title(shelf.title)).font(.inter(23, .semibold, relativeTo: .body)).tracking(-0.6).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, BrowseMetrics.gutter).padding(.bottom, 12)
    }

    private var cards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(Array(shelf.items.enumerated()), id: \.offset) { position, item in
                    VStack(alignment: .leading, spacing: 8) {
                        ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                            .frame(width: 132, height: 132)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                            let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                            if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
                        }
                    }
                    .frame(width: 132, alignment: .leading)
                    .prismTap(item, onOpen: onOpen, onMenu: onMenu)
                    .prefetchingCovers(after: position, in: shelf.items, ahead: 6, pixels: ArtworkSize.card) { [$0.thumbnailUrl] }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }

    private var songPages: some View {
        let per = 3
        let pages = stride(from: 0, to: shelf.items.count, by: per).map { Array(shelf.items[$0..<min($0 + per, shelf.items.count)]) }
        let pageWidth = width - BrowseMetrics.gutter * 2 - (pages.count > 1 ? 28 : 0)
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(pages.enumerated()), id: \.offset) { pageIndex, page in
                    VStack(spacing: 0) {
                        ForEach(Array(page.enumerated()), id: \.offset) { position, item in
                            songRow(item, number: ranked ? pageIndex * per + position + 1 : nil)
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

    private func songRow(_ item: ShelfItem, number: Int?) -> some View {
        HStack(spacing: 12) {
            if let number {
                Text("\(number)").font(.inter(26, .bold, relativeTo: .body)).tracking(-1).foregroundStyle(.secondary).frame(width: 30)
            }
            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 0)
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // A real button: as a bare image the tap fell through to the row and played the song.
            Button { onMenu?(item) } label: {
                Image(systemName: "ellipsis").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
                    .frame(width: 32, height: 32).background(Circle().fill(.white.opacity(0.1)))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.more)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .prismTap(item, onOpen: onOpen, onMenu: onMenu)
    }
}

/// The Reel hero, then the first shelf.
struct ReelHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(\.homeReelHero) private var hero
    @Environment(\.homeReelChips) private var chips
    @Environment(\.homeReelPicks) private var picks
    @Environment(\.homeReelRecents) private var recents

    /// Room for the bar above, which the full-screen hero runs up under.
    private var barClearance: CGFloat {
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow
        return (window?.safeAreaInsets.top ?? 59) + 54
    }

    /// In a custom Home the layout has no Top Picks to lead with, so the section's own items turn the hero.
    @ViewBuilder
    private var shelfHero: some View {
        let entries = shelf.items.filter { $0.thumbnailUrl != nil }.prefix(6).enumerated().map { position, item in
            ReelEntry(id: "\(position).\(item.title)", eyebrow: ShelfLocalization.title(shelf.title), title: item.title,
                      subtitle: ShelfLocalization.cardSubtitle(item.subtitle), image: item.thumbnailUrl,
                      action: "Open", onTap: { onOpen(item) })
        }
        if !entries.isEmpty {
            ReelHero(entries: Array(entries), width: max(width - BrowseMetrics.gutter * 2, 1), bleeds: false)
                .padding(.horizontal, BrowseMetrics.gutter)
                .padding(.bottom, 16)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let picks {
                // A look chosen from the hero's button: the picks as those cards in place of the full-screen hero.
                picks.padding(.top, barClearance)
            } else if let hero {
                hero
            } else {
                shelfHero
            }
            chips
            if let recents {
                StyledShelfRow(style: style, shelf: recents, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
            }
            if !shelf.items.isEmpty {
                ReelShelfRow(style: style, shelf: shelf, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

/// Reel's hero runs up under the bar, so the bar gives up its own background.
struct ReelBarClear: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .ignoresSafeArea(.container, edges: on ? .top : [])
                .toolbarBackgroundVisibility(on ? .hidden : .automatic, for: .navigationBar)
                .scrollEdgeEffectHidden(on, for: .top)
        } else if #available(iOS 18.0, *) {
            content.toolbarBackgroundVisibility(on ? .hidden : .automatic, for: .navigationBar)
        } else {
            content
        }
    }
}

extension ReelEntry {
    /// The cards for a set of Top Picks (at most six): artist cards read "Because you listen to <artist>", over a
    /// song of theirs when there is one. A tap opens the pick (`onTap`, with its title).
    static func pickEntries(_ picks: [TopPick], name: String?, onTap: @escaping (TopPick, String) -> Void,
                            onAction: @escaping (TopPick, String, PickMenuAction) -> Void = { _, _, _ in }) -> [ReelEntry] {
        let entries: [ReelEntry] = picks.prefix(8).map { pick in
            let title = pick.title.isEmpty ? TopPicks.stationTitle(name) : pick.title
            var because: String?, shown = title
            switch pick.kind {
            case .featuredArtist(_, let songs): because = title; shown = songs.first?.title ?? title
            case .artistAndSimilar: because = title.replacingOccurrences(of: " & Similar", with: "")
            case .latestRelease: because = pick.eyebrow.hasPrefix("New from ") ? String(pick.eyebrow.dropFirst(9)) : nil
            default: break
            }
            var isRoll = false
            if case .randomPlay = pick.kind { isRoll = true }
            return ReelEntry(id: pick.id, eyebrow: pick.eyebrow, title: shown, subtitle: "", image: pick.image ?? (isRoll ? pick.covers.first : nil),
                             action: isRoll ? "Roll" : "Play", onTap: { onTap(pick, title) }, because: because,
                             isRoll: isRoll, covers: isRoll ? pick.covers : [],
                             menu: menuItems(pick, title: title, onTap: onTap, onAction: onAction))
        }
        return worded(interleaved(entries))
    }

    /// The long-press lines for a pick: the same as its card in the Top Picks row.
    static func menuItems(_ pick: TopPick, title: String, onTap: @escaping (TopPick, String) -> Void,
                          onAction: @escaping (TopPick, String, PickMenuAction) -> Void) -> [ReelMenuItem] {
        switch pick.kind {
        case .replay: return []
        case .randomPlay: return [ReelMenuItem(title: "Roll", symbol: "dice") { onTap(pick, title) }]
        case .latestRelease: return [ReelMenuItem(title: L10n.play, symbol: AppSymbol.play) { onTap(pick, title) }]
        default:
            return [(L10n.play, AppSymbol.play, PickMenuAction.play), (L10n.shuffle, AppSymbol.shuffle, .shuffle),
                    (L10n.playNext, AppSymbol.playNext, .playNext), (L10n.addToQueue, AppSymbol.addToQueue, .addToQueue)]
                .map { line in ReelMenuItem(title: line.0, symbol: line.1) { onAction(pick, title, line.2) } }
        }
    }

    /// A song the listener may like, found from one they play: the seed, and whether they liked it.
    struct Discover {
        let song: Song
        let seed: Song
        let seedLiked: Bool
    }

    /// One card per discovery. The words ahead of the name follow the seed: "You may also like" leads, then
    /// "More from" when the artist is shared, "Because you like" for a liked seed, then "Because you played" and
    /// "Inspired by" — never the same words twice running, or more than twice in all.
    static func discoverEntries(_ found: [Discover], onTap: @escaping (Song) -> Void) -> [ReelEntry] {
        var used: [String] = []
        return found.enumerated().map { index, item in
            let artist = item.song.artist.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            let shared = !artist.isEmpty && item.seed.artist.localizedCaseInsensitiveContains(artist)
            var options: [(lead: String, name: String)] = []
            if index == 0 { options.append(("You may also like", "")) }
            if shared { options.append(("More from", artist)) }
            if item.seedLiked { options.append(("Because you like", item.seed.title)) }
            options.append(("Because you played", item.seed.title))
            options.append(("Inspired by", item.seed.title))
            options.append(("You may also like", ""))
            let pick = options.first { option in option.lead != used.last && used.filter { $0 == option.lead }.count < 2 } ?? options[0]
            used.append(pick.lead)
            return ReelEntry(id: "disc-\(item.song.videoId)", eyebrow: "For you", title: item.song.title, subtitle: "",
                             image: item.song.thumbnailUrl, action: "Play", onTap: { onTap(item.song) }, because: pick.name, lead: pick.lead)
        }
    }

    /// Two lists taken in turns.
    static func inTurns(_ a: [ReelEntry], _ b: [ReelEntry]) -> [ReelEntry] {
        var out: [ReelEntry] = [], x = a.makeIterator(), y = b.makeIterator()
        while true {
            let first = x.next(), second = y.next()
            if first == nil && second == nil { break }
            if let first { out.append(first) }
            if let second { out.append(second) }
        }
        return out
    }

    /// The cards about an artist and the cards made for the listener, taken in turns, so neither kind is piled behind the other.
    private static func interleaved(_ entries: [ReelEntry]) -> [ReelEntry] {
        let about = entries.filter { $0.because != nil }, madeFor = entries.filter { $0.because == nil }
        var out: [ReelEntry] = [], a = about.makeIterator(), b = madeFor.makeIterator()
        while true {
            let x = a.next(), y = b.next()
            if x == nil && y == nil { break }
            if let x { out.append(x) }
            if let y { out.append(y) }
        }
        return out
    }

    /// The words ahead of each artist's name, never the same twice running or more than twice in all.
    private static func worded(_ entries: [ReelEntry]) -> [ReelEntry] {
        var used: [String] = []
        return entries.map { entry in
            guard entry.because != nil, !entry.eyebrow.hasPrefix("New from ") else { return entry }
            let options = entry.id.hasPrefix("featured-") ? ["More from", "Because you listen to", "Inspired by"]
                                                          : ["Because you listen to", "More from", "Inspired by"]
            let lead = options.first { option in option != used.last && used.filter { $0 == option }.count < 2 } ?? options[0]
            used.append(lead)
            var changed = entry
            changed.lead = lead
            return changed
        }
    }
}
