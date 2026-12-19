import BitChordCore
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
}

// MARK: - Blur in

/// Rises, fades and un-blurs once the first time the view appears; never again on this launch's scrolling.
struct ReelAppear: ViewModifier {
    let key: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    private static var seen = Set<String>()

    func body(content: Content) -> some View {
        let done = shown || Self.seen.contains(key) || reduceMotion
        content
            .blur(radius: done ? 0 : 14)
            .opacity(done ? 1 : 0)
            .offset(y: done ? 0 : 22)
            .onAppear {
                guard !done else { return }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.88)) { shown = true }
                Self.seen.insert(key)
            }
    }
}

extension View {
    func reelAppear(_ key: String) -> some View { modifier(ReelAppear(key: key)) }
}

// MARK: - Hero

struct ReelEntry: Identifiable {
    let id: String
    let eyebrow: String
    let title: String
    let subtitle: String
    let image: String?
    let action: String
    let onTap: () -> Void
}

/// The incoming card's window: its left edge sweeps across, bowed out in the middle while it moves.
struct ReelWipe: Shape {
    var left: CGFloat
    var bow: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(left, bow) }
        set { left = newValue.first; bow = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: left, y: 0))
        path.addQuadCurve(to: CGPoint(x: left, y: rect.height), control: CGPoint(x: left - bow * 2, y: rect.height / 2))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct ReelHero: View {
    let entries: [ReelEntry]
    let width: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current = 0
    @State private var progress: CGFloat = 0
    @State private var dragging = false
    @State private var entered = false

    private static let turn = Animation.timingCurve(0.32, 0, 0.15, 1, duration: 1.15)

    var body: some View {
        let count = entries.count
        let pageW = max(width - BrowseMetrics.gutter * 2, 1)
        let height = min(pageW * 1.18, 500)
        let here = entries[current % count]
        let next = entries[(current + 1) % count]
        ZStack(alignment: .bottomLeading) {
            slide(here, textBlur: 18 * progress, shift: -progress * pageW * 0.12)
                .blur(radius: 22 * progress)
            if count > 1 {
                slide(next, textBlur: 18 * (1 - progress), shift: 0)
                    .scaleEffect(1.06 - 0.06 * progress)
                    .clipShape(ReelWipe(left: (1 - progress) * pageW, bow: min(progress * 8, (1 - progress) * 8) * 11))
            }
            pill(here)
                .padding(18)
            if count > 1 { dots(count).frame(maxWidth: .infinity, alignment: .trailing).padding(22) }
        }
        .frame(width: pageW, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { here.onTap() }
        .gesture(count > 1 ? drag(pageW) : nil)
        .task(id: current) { await autoAdvance() }
        .padding(.horizontal, BrowseMetrics.gutter)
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

    private func slide(_ entry: ReelEntry, textBlur: CGFloat, shift: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Color(white: 0.1)
            ArtworkImage(entry.image, pixels: ArtworkSize.header, cornerRadius: 0)
                .scaledToFill()
                .scaleEffect(1.15)
                .offset(x: shift)
            LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.eyebrow.uppercased()).font(.caption.weight(.bold)).tracking(1.4).opacity(0.8)
                Text(entry.title).font(.system(size: 34, weight: .bold)).tracking(-0.8).lineLimit(2)
                if !entry.subtitle.isEmpty { Text(entry.subtitle).font(.subheadline).opacity(0.75).lineLimit(1) }
                Color.clear.frame(height: 52)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22).padding(.bottom, 14)
            .blur(radius: textBlur)
            .offset(y: textBlur * 1.6)
            .opacity(1 - Double(textBlur) / 30)
        }
        .clipped()
    }

    private func pill(_ entry: ReelEntry) -> some View {
        Label(entry.action, systemImage: entry.action == "Pause" ? "pause.fill" : "play.fill")
            .font(.subheadline.weight(.bold)).foregroundStyle(.black)
            .padding(.horizontal, 20).frame(height: 40)
            .background(Capsule().fill(.white.opacity(0.78)))
            .offset(x: progress * 14)
            .opacity(1 - Double(progress) * 0.6)
            .accessibilityHidden(true)
    }

    private func dots(_ count: Int) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(.white.opacity(i == current % count ? 0.95 : 0.4))
                    .frame(width: i == current % count ? 16 : 6, height: 6)
            }
        }
        .animation(.smooth(duration: 0.3), value: current)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, -8)
        .rotationEffect(.degrees(0))
        .accessibilityHidden(true)
    }

    private func drag(_ pageW: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                dragging = true
                progress = min(max(-value.translation.width / pageW, 0), 1)
            }
            .onEnded { value in
                let advance = progress > 0.3 || -value.predictedEndTranslation.width > pageW * 0.6
                dragging = false
                if advance { Task { await turn() } } else { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { progress = 0 } }
            }
    }

    private func turn() async {
        withAnimation(Self.turn) { progress = 1 }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 1150))
        var instant = Transaction(animation: nil)
        instant.disablesAnimations = true
        withTransaction(instant) {
            current += 1
            progress = 0
        }
    }

    private func autoAdvance() async {
        guard entries.count > 1, !reduceMotion else { return }
        try? await Task.sleep(for: .seconds(5.5))
        guard !Task.isCancelled, !dragging, progress == 0 else { return }
        await turn()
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
        .reelAppear("reel.shelf.\(shelf.title)")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(shelf.isMostlySongs ? "Songs" : "Music").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(ShelfLocalization.title(shelf.title)).font(.system(size: 23, weight: .bold)).tracking(-0.6).lineLimit(1)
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
                            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                            if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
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
                Text("\(number)").font(.system(size: 26, weight: .heavy)).tracking(-1).foregroundStyle(.secondary).frame(width: 30)
            }
            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 0)
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "ellipsis").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
                .frame(width: 32, height: 32).background(Circle().fill(.white.opacity(0.1))).accessibilityHidden(true)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            if !shelf.items.isEmpty {
                ReelShelfRow(style: style, shelf: shelf, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}
