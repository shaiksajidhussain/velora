import BitChordCore
import SwiftUI
import Theming

// The gallery miniatures for the Home and Now Playing layouts (Phase 4). Each is a still schematic
// of the layout's structure (where the artwork sits, how large, how the type and the controls are
// set) drawn from shapes and the playing cover, not a live copy of the layout: a gallery of ten
// tiles never builds ten Homes or ten players.

// MARK: - Home

/// A miniature Home in a layout.
struct HomeLayoutPreview: View {
    let style: HomeStyle
    let palette: ArtworkPalette
    let art: String?
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var windowScheme

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width - 20
            ZStack(alignment: .topLeading) {
                HomeStyleBackdrop(style: style, heroArt: art)
                VStack(alignment: .leading, spacing: 8) {
                    content(w)
                }
                .padding(10)
            }
            .environment(\.colorScheme, style.scheme ?? windowScheme)
            .foregroundStyle(.primary)
        }
        .allowsHitTesting(false)
    }

    private var accent: Color { style.accent(in: theme) }

    private func art(_ width: CGFloat, _ height: CGFloat, _ shape: some Shape = Rectangle()) -> some View {
        GalleryArt(art: art, palette: palette).frame(width: width, height: height).clipShape(shape)
    }

    private func line(_ width: CGFloat, _ height: CGFloat = 5, _ opacity: Double = 0.7) -> some View {
        Capsule().fill(Color.primary.opacity(opacity)).frame(width: width, height: height)
    }

    private func title(_ text: String, serif: Bool = false) -> some View {
        Text(text).font(.system(size: 15, weight: serif ? .semibold : .heavy, design: serif ? .serif : .default))
    }

    @ViewBuilder
    private func content(_ w: CGFloat) -> some View {
        switch style {
        case .signature:
            title("Listen Now")
            art(w * 0.7, w * 0.8, UnevenRoundedRectangle(topLeadingRadius: w * 0.35, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: w * 0.35))
                .shadow(color: accent.opacity(0.5), radius: 10)
                .frame(maxWidth: .infinity)
            shelf(w, count: 3, shape: UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 14))
        case .nativeElegance:
            title("Listen Now")
            art(w, w * 0.6, RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in art((w - 6) / 2, (w - 6) / 2, RoundedRectangle(cornerRadius: 8, style: .continuous)) }
            }
            line(w * 0.5)
        case .cinematic:
            art(w + 20, w * 0.95)
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) { line(w * 0.6, 9, 0.95).padding(.leading, 10) }
                .padding([.horizontal, .top], -10)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in art((w - 12) / 3, (w - 12) / 3 * 1.5, RoundedRectangle(cornerRadius: 4)) }
            }
        case .mosaicFlow:
            title("Listen Now")
            HStack(spacing: 3) {
                art(w * 0.62, w * 0.62)
                VStack(spacing: 3) {
                    art(w * 0.38 - 3, w * 0.31 - 1.5)
                    art(w * 0.38 - 3, w * 0.31 - 1.5)
                }
            }
            shelf(w, count: 3, shape: Rectangle(), gap: 3)
        case .editorialStudio:
            Text("TUESDAY").font(.system(size: 8, weight: .semibold)).tracking(1.5).foregroundStyle(accent)
            title("Today", serif: true)
            art(w, w * 0.56, Rectangle())
            ForEach(1..<4, id: \.self) { n in
                HStack(spacing: 8) {
                    Text("\(n)").font(.system(size: 13, weight: .regular, design: .serif)).foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 3) { line(w * 0.5); line(w * 0.3, 4, 0.35) }
                }
                Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 0.5)
            }
        case .coverStories:
            title("Stories")
            HStack(alignment: .top, spacing: 8) {
                art(w * 0.82, w * 1.12, RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 5) {
                            line(w * 0.45, 7, 0.95)
                            Capsule().fill(.white).frame(width: 36, height: 14)
                        }
                        .foregroundStyle(.white)
                        .padding(10)
                    }
                art(w * 0.3, w * 1.12, RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .frame(width: w, alignment: .leading)
            .clipped()
        case .compactDaily:
            title("Good evening")
            let cell = (w - 6) / 2
            LazyVGrid(columns: [GridItem(.fixed(cell), spacing: 6), GridItem(.fixed(cell), spacing: 6)], spacing: 6) {
                ForEach(0..<6, id: \.self) { _ in
                    HStack(spacing: 5) {
                        art(22, 22, RoundedRectangle(cornerRadius: 3))
                        line(cell * 0.4, 4)
                        Spacer(minLength: 0)
                    }
                    .frame(width: cell, height: 22)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 4))
                }
            }
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 6) {
                    art(20, 20, RoundedRectangle(cornerRadius: 3))
                    VStack(alignment: .leading, spacing: 3) { line(w * 0.45, 4); line(w * 0.25, 3, 0.35) }
                }
            }
        case .modularBento:
            title("Listen Now")
            art(w, w * 0.42, RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 5) {
                art(w * 0.58, w * 0.58, RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(spacing: 5) {
                    art(w * 0.42 - 5, w * 0.29 - 2.5, RoundedRectangle(cornerRadius: 10, style: .continuous))
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(accent.opacity(0.25))
                        .frame(width: w * 0.42 - 5, height: w * 0.29 - 2.5)
                }
            }
        case .artistFirst:
            title("Your artists")
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    art((w - 16) / 3, (w - 16) / 3, Circle())
                        .overlay { if i == 0 { Circle().strokeBorder(accent, lineWidth: 2.5) } }
                }
            }
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { _ in line((w - 12) / 3 * 0.7, 4) }
            }
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { _ in art((w - 8) / 2, (w - 8) / 2, Circle()) }
            }
        case .coverflow:
            title("Listen Now")
            let side = w * 0.58
            ZStack {
                art(side * 0.8, side * 0.8, RoundedRectangle(cornerRadius: 6))
                    .rotation3DEffect(.degrees(45), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .offset(x: -w * 0.34).opacity(0.7)
                art(side * 0.8, side * 0.8, RoundedRectangle(cornerRadius: 6))
                    .rotation3DEffect(.degrees(-45), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .offset(x: w * 0.34).opacity(0.7)
                art(side, side, RoundedRectangle(cornerRadius: 8))
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
            }
            .frame(width: w, height: side)
            VStack(spacing: 3) { line(w * 0.4, 6, 0.9); line(w * 0.25, 4, 0.4) }.frame(maxWidth: .infinity)
            shelf(w, count: 4, shape: RoundedRectangle(cornerRadius: 4))
        }
    }

    private func shelf(_ w: CGFloat, count: Int, shape: some Shape, gap: CGFloat = 6) -> some View {
        let side = (w - gap * CGFloat(count - 1)) / CGFloat(count)
        return HStack(spacing: gap) {
            ForEach(0..<count, id: \.self) { _ in art(side, side, shape) }
        }
    }
}

// MARK: - Now Playing

/// A miniature player in a layout: its backdrop, the cover's size, shape and place, what fills the
/// rest of the slot, and how the controls are set.
struct PlayerLayoutPreview: View {
    let style: PlayerStyle
    let palette: ArtworkPalette
    let art: String?

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .top) {
                backdrop
                VStack(alignment: .leading, spacing: 8) {
                    switch style {
                    case .lyricsFirst: lyricsPane(w)
                    case .queueFocus: queuePane(w)
                    default: mainPane(w)
                    }
                    Spacer(minLength: 0)
                    deck
                }
                .padding(.bottom, 12)
            }
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var backdrop: some View {
        if style.skipsMesh {
            Color.black
        } else if style == .fullBleed {
            RGB(palette.background).scaled(0.45).color
        } else if style == .hiFiStudio {
            Color(white: 0.06)
        } else if style.standsOnBlur {
            GalleryArt(art: art, palette: palette).blur(radius: 18).overlay(Color.black.opacity(0.4))
        } else if style.drawsSoftSurface {
            SoftTouchSurface.colour(palette: palette, lightTheme: false).color
        } else {
            LinearGradient(colors: [RGB(palette.background).color, .black], startPoint: .top, endPoint: .bottom)
        }
    }

    private func line(_ width: CGFloat, _ height: CGFloat = 6, _ opacity: Double = 0.9) -> some View {
        Capsule().fill(.white.opacity(opacity)).frame(width: width, height: height)
    }

    private func cover(_ side: CGFloat) -> some View {
        GalleryArt(art: art, palette: palette)
            .frame(width: side, height: side)
            .modifier(SleeveStyling(style: style, isPlaying: false))
            .clipShape(RoundedRectangle(cornerRadius: min(style.sleeveCorner(side: side) * 0.6, side / 2), style: .continuous))
    }

    @ViewBuilder
    private func mainPane(_ w: CGFloat) -> some View {
        let slot = w - 24
        if style.forcesFullBleed {
            GalleryArt(art: art, palette: palette)
                .frame(width: w, height: w * 0.95)
                .clipped()
                .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottom) {
                    if style == .portraitCinema {
                        Image(systemName: "play.fill").font(.system(size: 14)).foregroundStyle(.white)
                            .frame(width: 34, height: 34).glassSurface(in: Circle()).padding(.bottom, 10)
                    }
                }
            if style.deckOnPanel {
                credits(w)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial).padding(.horizontal, 6))
            } else {
                credits(w)
            }
        } else {
            let side = slot * style.sleeveScale
            ZStack(alignment: Alignment(horizontal: style.sleeveAnchor == .topLeading ? .leading : .center, vertical: .top)) {
                Color.clear.frame(width: slot, height: slot)
                cover(side)
                switch style {
                case .typographyFirst:
                    VStack(alignment: .leading, spacing: 5) {
                        line(slot * 0.9, 13, 1)
                        line(slot * 0.6, 13, 1)
                        line(slot * 0.4, 6, 0.5).padding(.top, 2)
                    }
                    .frame(width: slot, height: slot, alignment: .bottomLeading)
                case .vinyl:
                    ZStack {
                        Circle().fill(Color(white: 0.06)).frame(width: slot * 0.96, height: slot * 0.96)
                        ForEach(0..<6, id: \.self) { i in
                            Circle().strokeBorder(.white.opacity(0.06), lineWidth: 0.5).padding(CGFloat(i) * 6 + 4)
                        }
                        .frame(width: slot * 0.96, height: slot * 0.96)
                    }
                    .zIndex(-1)
                    ZStack {
                        Capsule().fill(Color(white: 0.8)).frame(width: 2.5, height: slot * 0.6)
                            .rotationEffect(.degrees(22), anchor: .top)
                            .frame(width: slot, height: slot, alignment: .topTrailing)
                            .offset(x: -slot * 0.08)
                    }
                case .orbitGlass:
                    ZStack {
                        Circle().strokeBorder(.white.opacity(0.18), lineWidth: 5).frame(width: side + 14, height: side + 14)
                        Circle().trim(from: 0, to: 0.35).stroke(.white, lineWidth: 2).rotationEffect(.degrees(-90))
                            .frame(width: side + 9, height: side + 9)
                        HStack {
                            GalleryArt(art: art, palette: palette).frame(width: 22, height: 22).clipShape(Circle()).opacity(0.6)
                            Spacer()
                            GalleryArt(art: art, palette: palette).frame(width: 22, height: 22).clipShape(Circle()).opacity(0.6)
                        }
                        .frame(width: slot + 8)
                    }
                    .frame(width: slot, height: slot)
                case .softTouch:
                    Circle().fill(.white.opacity(0.06)).frame(width: side + 16, height: side + 16)
                        .shadow(color: .black.opacity(0.45), radius: 8, x: 5, y: 5)
                        .shadow(color: .white.opacity(0.08), radius: 6, x: -4, y: -4)
                        .frame(width: slot, height: slot)
                        .zIndex(-1)
                case .hiFiStudio:
                    VStack(alignment: .leading, spacing: 5) {
                        Text("1:24").font(.system(size: 22, weight: .light, design: .monospaced)).foregroundStyle(.white)
                        Rectangle().fill(.white.opacity(0.15)).frame(height: 0.5)
                        HStack {
                            ForEach(0..<4, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 2) { line(14, 3, 0.4); line(20, 4, 0.85) }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(width: slot, height: slot, alignment: .bottomLeading)
                default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
            credits(w)
        }
    }

    private func credits(_ w: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            line(w * 0.45, 7)
            line(w * 0.3, 5, 0.5)
        }
        .padding(.horizontal, 12)
    }

    private func thumbHeader(_ w: CGFloat) -> some View {
        HStack(spacing: 8) {
            GalleryArt(art: art, palette: palette).frame(width: 30, height: 30).clipShape(RoundedRectangle(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 3) { line(w * 0.35, 5); line(w * 0.22, 4, 0.5) }
        }
        .padding(.horizontal, 12)
        .padding(.top, 16)
    }

    @ViewBuilder
    private func lyricsPane(_ w: CGFloat) -> some View {
        thumbHeader(w)
        VStack(alignment: .leading, spacing: 9) {
            line(w * 0.55, 9, 0.35)
            line(w * 0.7, 11, 1)
            line(w * 0.62, 11, 1)
            line(w * 0.5, 9, 0.35)
            line(w * 0.66, 9, 0.35)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    @ViewBuilder
    private func queuePane(_ w: CGFloat) -> some View {
        thumbHeader(w)
        VStack(alignment: .leading, spacing: 7) {
            ForEach(0..<5, id: \.self) { i in
                HStack(spacing: 7) {
                    GalleryArt(art: art, palette: palette).frame(width: 20, height: 20).clipShape(RoundedRectangle(cornerRadius: 3))
                        .opacity(i == 0 ? 1 : 0.7)
                    VStack(alignment: .leading, spacing: 2) { line(w * 0.4, 4, i == 0 ? 1 : 0.7); line(w * 0.25, 3, 0.35) }
                    Spacer(minLength: 0)
                    Image(systemName: "line.3.horizontal").font(.system(size: 8)).foregroundStyle(.white.opacity(0.4))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var deck: some View {
        let compact = style.deckCompact
        return VStack(spacing: compact ? 4 : 6) {
            if style.deckHairline { Rectangle().fill(.white.opacity(0.35)).frame(height: 0.5) }
            Capsule().fill(.white.opacity(0.3)).frame(height: 3)
            HStack(spacing: compact ? 14 : 20) {
                Image(systemName: "backward.fill")
                    .modifier(PreviewKey(soft: style == .softTouch, side: 20))
                Image(systemName: "play.fill").font(.system(size: compact ? 12 : 17))
                    .modifier(PreviewKey(soft: style == .softTouch, side: 28))
                Image(systemName: "forward.fill")
                    .modifier(PreviewKey(soft: style == .softTouch, side: 20))
            }
            .font(.system(size: compact ? 9 : 12))
            .foregroundStyle(.white)
            .padding(.vertical, 4)
            .padding(.horizontal, style.deckOnGlass ? 14 : 0)
            .modifier(PreviewDeckSurface(onGlass: style.deckOnGlass))
        }
        .padding(.horizontal, 12)
    }
}

/// Soft Touch's sculpted keys, in miniature.
private struct PreviewKey: ViewModifier {
    let soft: Bool
    let side: CGFloat
    func body(content: Content) -> some View {
        if soft {
            content.frame(width: side, height: side)
                .background(Circle().fill(.white.opacity(0.08)).shadow(color: .black.opacity(0.4), radius: 3, x: 2, y: 2))
        } else {
            content
        }
    }
}

struct PreviewDeckSurface: ViewModifier {
    let onGlass: Bool
    func body(content: Content) -> some View {
        if onGlass { content.glassSurface(in: Capsule()) } else { content }
    }
}
