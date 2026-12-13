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

    /// A sleeve with its record peeking out above.
    private func sleeve(_ side: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Circle().fill(Color(white: 0.1)).frame(width: side * 0.9, height: side * 0.9)
            art(side, side, RoundedRectangle(cornerRadius: 2)).padding(.top, side * 0.16)
        }
        .frame(width: side, height: side * 1.16)
    }

    private func title(_ text: String, serif: Bool = false) -> some View {
        Text(text).font(.system(size: 15, weight: serif ? .semibold : .heavy, design: serif ? .serif : .default))
    }

    @ViewBuilder
    private func content(_ w: CGFloat) -> some View {
        switch style {
        case .dotWidgets, .brutalPoster:
            if let line = style.line { LinePreview(line: line, page: .home, palette: palette, art: art).frame(height: w * 1.67) }
        case .matrixTerminal, .amberCRT, .cyberTerminal, .unixMinimal, .retroSystem, .dosClassic:
            TerminalPreview(kit: TerminalKit.current(style.terminalLook ?? .matrix))
        case .monthlyPulse:
            line(w * 0.7, 7, 0.4)
            title("1,905 min")
            HStack(spacing: 5) {
                ForEach(1..<4, id: \.self) { n in
                    art((w - 10) / 3, w * 0.48, RoundedRectangle(cornerRadius: 6))
                        .overlay(alignment: .topLeading) { Text("\(n)").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).padding(4) }
                }
            }
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 5) { art(18, 18, RoundedRectangle(cornerRadius: 3)); line(w * 0.55, 4) }
            }
        case .soundIndex:
            Text("SOUNDS").font(.system(size: 30, weight: .black).width(.compressed))
            Capsule().fill(accent).frame(width: 28, height: 2)
            ForEach(0..<4, id: \.self) { _ in
                HStack(spacing: 6) {
                    art(w * 0.26, w * 0.17, RoundedRectangle(cornerRadius: 4))
                    VStack(alignment: .leading, spacing: 3) { line(w * 0.38, 4); line(w * 0.28, 3, 0.35) }
                    Spacer(minLength: 0)
                }
                .padding(4)
                .frame(width: w)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
            }
        case .glassConsole:
            VStack(spacing: 8) {
                HStack(spacing: 5) { art(20, 20, RoundedRectangle(cornerRadius: 5)); line(w * 0.4, 4); Spacer(minLength: 0) }
                ZStack {
                    Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 1).frame(width: w * 0.5, height: w * 0.5)
                    Circle().fill(Color.primary).frame(width: w * 0.22, height: w * 0.22)
                }
                HStack(spacing: 8) { ForEach(0..<4, id: \.self) { _ in Circle().fill(Color.primary.opacity(0.14)).frame(width: 18, height: 18) } }
            }
            .padding(8)
            .frame(width: w)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in art((w - 6) / 2, w * 0.3, RoundedRectangle(cornerRadius: 10)) }
            }
        case .hello:
            title("Hey, Alex")
            HStack(spacing: 4) {
                Capsule().fill(accent).frame(width: w * 0.18, height: 12)
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.primary.opacity(0.12)).frame(width: w * 0.22, height: 12) }
            }
            .frame(width: w, alignment: .leading)
            .clipped()
            art(w, w * 0.5, RoundedRectangle(cornerRadius: 12))
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 6) {
                    art(22, 22, RoundedRectangle(cornerRadius: 6)); line(w * 0.45, 4); Spacer(minLength: 0)
                    Circle().fill(Color.primary.opacity(0.14)).frame(width: 14, height: 14)
                }
                .frame(width: w)
            }
        case .softPress:
            title("Good evening")
            art(w * 0.56, w * 0.56, Circle())
                .padding(6)
                .background(Circle().fill(Color.primary.opacity(0.08)).shadow(color: .black.opacity(0.25), radius: 5, x: 4, y: 4))
                .frame(width: w)
            HStack(spacing: 10) {
                Circle().fill(Color.primary.opacity(0.12)).frame(width: 18, height: 18)
                Circle().fill(accent).frame(width: 26, height: 26)
                Circle().fill(Color.primary.opacity(0.12)).frame(width: 18, height: 18)
            }
            .frame(width: w)
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { _ in
                    art((w - 8) / 2 - 12, w * 0.26, RoundedRectangle(cornerRadius: 7))
                        .padding(6)
                        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
                }
            }
        case .afterglow:
            art(w * 0.66, w * 0.66, RoundedRectangle(cornerRadius: 10))
                .shadow(color: accent.opacity(0.6), radius: 18)
                .frame(width: w)
                .padding(.top, 10)
            VStack(spacing: 4) { line(w * 0.45, 7, 0.95); line(w * 0.3, 4, 0.4) }.frame(width: w)
            Circle().fill(Color.primary).frame(width: 26, height: 26).frame(width: w)
            HStack(spacing: 5) { ForEach(0..<5, id: \.self) { _ in art((w - 20) / 5, (w - 20) / 5, RoundedRectangle(cornerRadius: 4)) } }
        case .offset:
            title("Listen slowly.")
            HStack(alignment: .top, spacing: 8) {
                art(w * 0.6, w * 0.76)
                art(w * 0.4 - 8, w * 0.4 - 8).padding(.top, 24)
            }
            HStack(alignment: .top, spacing: 8) {
                art(w * 0.4 - 8, w * 0.4 - 8).padding(.top, 10)
                art(w * 0.6, w * 0.6)
            }
        case .daylight:
            title("Evening")
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<16, id: \.self) { i in
                    Capsule().fill(Color.primary.opacity(i == 12 ? 1 : 0.3))
                        .frame(width: (w - 30) / 16, height: [5, 4, 4, 8, 14, 16, 11, 13, 17, 14, 18, 22, 28, 24, 18, 10][i])
                }
            }
            HStack(spacing: 8) {
                art(w * 0.36, w * 0.36, RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 5) { line(w * 0.3, 6, 0.95); line(w * 0.22, 4, 0.4); Circle().fill(Color.primary).frame(width: 16, height: 16) }
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(width: w)
            .background(Color.primary.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: 6) { art(20, 20, Circle()); line(w * 0.45, 4) }
            }
        case .orbit:
            title("Your orbit")
            ZStack {
                art(w * 0.5, w * 0.5, Circle()).offset(x: -w * 0.02, y: 0)
                art(w * 0.27, w * 0.27, Circle()).offset(x: w * 0.34, y: -w * 0.26)
                art(w * 0.3, w * 0.3, Circle()).offset(x: -w * 0.3, y: w * 0.34)
                art(w * 0.34, w * 0.34, Circle()).offset(x: w * 0.28, y: w * 0.31)
                art(w * 0.2, w * 0.2, Circle()).offset(x: -w * 0.34, y: -w * 0.27)
            }
            .frame(width: w, height: w)
            line(w * 0.6, 5)
        case .strata:
            VStack(spacing: -10) {
                ForEach(0..<4, id: \.self) { depth in
                    VStack(alignment: .leading, spacing: 5) {
                        line(w * 0.4, 5, 0.85)
                        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in art((w - 26) / 3, w * 0.2, RoundedRectangle(cornerRadius: 6)) } }
                    }
                    .padding(8)
                    .padding(.bottom, 8)
                    .frame(width: w)
                    .background(Color.primary.opacity(0.05 + 0.04 * Double(depth)), in: UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14))
                }
            }
        case .signature:
            title("Listen Now")
            art(w * 0.7, w * 0.8, UnevenRoundedRectangle(topLeadingRadius: w * 0.35, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: w * 0.35))
                .shadow(color: accent.opacity(0.5), radius: 10)
                .frame(maxWidth: .infinity)
            shelf(w, count: 3, shape: UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 14))
        case .dailyFeed:
            // Nine tiles, their dots, then song rows.
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 4) { ForEach(0..<3, id: \.self) { _ in art((w - 8) / 3, (w - 8) / 3, RoundedRectangle(cornerRadius: 4)) } }
            }
            HStack(spacing: 4) { ForEach(0..<3, id: \.self) { dot in Circle().fill(dot == 0 ? accent : Color.primary.opacity(0.2)).frame(width: 4, height: 4) } }
                .frame(width: w)
            line(w * 0.4, 6, 0.9)
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 5) {
                    art(w * 0.14, w * 0.14, RoundedRectangle(cornerRadius: 3))
                    VStack(alignment: .leading, spacing: 3) { line(w * 0.5, 4, 0.85); line(w * 0.32, 3, 0.4) }
                }
                .frame(width: w, alignment: .leading)
            }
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
                    Text("\(n)").font(.system(size: 13, weight: .regular, design: .serif)).fontDesign(.serif).foregroundStyle(accent)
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
        case .galleryWall:
            title("Now showing", serif: true)
            HStack(alignment: .top, spacing: 7) {
                framed(w * 0.58, w * 0.72)
                VStack(spacing: 7) { framed(w * 0.42 - 7, w * 0.36 - 3.5); framed(w * 0.42 - 7, w * 0.36 - 3.5) }
            }
            HStack(alignment: .top, spacing: 7) { framed(w * 0.3, w * 0.38); framed(w * 0.34, w * 0.34); framed(w * 0.36 - 14, w * 0.26) }
        case .recordCrate:
            title("Now spinning")
            ZStack(alignment: .leading) {
                disc(w * 0.62).offset(x: w * 0.24)
                art(w * 0.66, w * 0.66, RoundedRectangle(cornerRadius: 2))
            }
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in
                    ZStack(alignment: .leading) {
                        disc(w * 0.3).offset(x: w * 0.12)
                        art(w * 0.32, w * 0.32, RoundedRectangle(cornerRadius: 2))
                    }
                    .frame(width: w * 0.47, alignment: .leading)
                }
            }
        case .cardDeck:
            title("Listen Now")
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.1)).frame(width: w * 0.8, height: w * 0.9).offset(y: 14)
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.16)).frame(width: w * 0.9, height: w * 0.9).offset(y: 7)
                art(w, w * 0.9, RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .frame(width: w, height: w * 0.9 + 14, alignment: .top)
            line(w * 0.5, 6, 0.9)
        case .polaroidWall:
            Text("Pinned up").font(.custom("Noteworthy-Bold", size: 15))
            ZStack {
                polaroid(w * 0.46).rotationEffect(.degrees(-8)).offset(x: -w * 0.24, y: 8)
                polaroid(w * 0.46).rotationEffect(.degrees(7)).offset(x: w * 0.24, y: 12)
                polaroid(w * 0.6).rotationEffect(.degrees(-2))
            }
            .frame(width: w, height: w * 0.82)
            HStack(spacing: 8) {
                polaroid((w - 16) / 3).rotationEffect(.degrees(3))
                polaroid((w - 16) / 3).rotationEffect(.degrees(-2))
                polaroid((w - 16) / 3).rotationEffect(.degrees(2))
            }
        case .radioDial:
            title("On air")
            HStack(spacing: 4) {
                art(w * 0.22, w * 0.22, RoundedRectangle(cornerRadius: 5)).opacity(0.55)
                art(w * 0.5, w * 0.5, RoundedRectangle(cornerRadius: 8))
                art(w * 0.22, w * 0.22, RoundedRectangle(cornerRadius: 5)).opacity(0.55)
            }
            .frame(maxWidth: .infinity)
            ZStack {
                HStack(spacing: 3.5) { ForEach(0..<22, id: \.self) { i in Rectangle().fill(Color.primary.opacity(0.35)).frame(width: 1, height: i % 5 == 0 ? 9 : 5) } }
                Rectangle().fill(accent).frame(width: 2, height: 14)
            }
            .frame(width: w, height: 14, alignment: .bottom)
            HStack(spacing: 6) {
                ForEach(1..<4) { n in
                    art((w - 12) / 3, (w - 12) / 3, RoundedRectangle(cornerRadius: 6))
                        .overlay(alignment: .topLeading) { Circle().fill(accent).frame(width: 9, height: 9).padding(3) }
                }
            }
        case .timeline:
            HStack(alignment: .top, spacing: 8) {
                VStack(spacing: 0) {
                    Circle().strokeBorder(accent, lineWidth: 2).frame(width: 9, height: 9)
                    Rectangle().fill(accent.opacity(0.4)).frame(width: 1.5, height: w * 0.62)
                    Circle().fill(accent).frame(width: 9, height: 9)
                    Rectangle().fill(accent.opacity(0.4)).frame(width: 1.5, height: w * 0.5)
                }
                VStack(alignment: .leading, spacing: 7) {
                    line(w * 0.4, 6, 0.9)
                    art(w - 17, (w - 17) * 0.56, RoundedRectangle(cornerRadius: 7))
                    line(w * 0.35, 6, 0.9)
                    HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in art((w - 27) / 3, (w - 27) / 3, RoundedRectangle(cornerRadius: 5)) } }
                }
            }
        case .mixtape:
            title("Side A")
            cassette(w)
            HStack(spacing: 6) { cassette((w - 6) / 2); cassette((w - 6) / 2) }
        case .filmStrip:
            title("Feature")
            filmFrame(w, w * 0.56)
            HStack(spacing: 0) { ForEach(0..<3, id: \.self) { _ in filmFrame(w / 3, w / 3 * 0.9) } }
        case .bookshelf:
            title("Staff pick", serif: true)
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 2) {
                    art(w * 0.4, w * 0.52, RoundedRectangle(cornerRadius: 2)).padding(.trailing, 4)
                    ForEach(0..<5, id: \.self) { i in
                        art(w * 0.08 + CGFloat(i % 3) * 2, w * (0.48 - CGFloat(i % 4) * 0.04), RoundedRectangle(cornerRadius: 1.5))
                            .overlay(Color.black.opacity(0.4))
                    }
                    Spacer(minLength: 0)
                }
                Rectangle().fill(Color(red: 0.4, green: 0.27, blue: 0.17)).frame(height: 5)
            }
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<9, id: \.self) { i in art(w * 0.09, w * (0.36 - CGFloat(i % 3) * 0.04), RoundedRectangle(cornerRadius: 1.5)).overlay(Color.black.opacity(0.4)) }
            }
            Rectangle().fill(Color(red: 0.4, green: 0.27, blue: 0.17)).frame(width: w, height: 5)
        case .ticketStubs:
            title("Tonight")
            ForEach(0..<3, id: \.self) { _ in ticket(w) }
        case .spotlight:
            HStack(spacing: 4) {
                Capsule().fill(accent).frame(width: w * 0.3, height: 12)
                ForEach(0..<2, id: \.self) { _ in Capsule().fill(Color.primary.opacity(0.12)).frame(width: w * 0.26, height: 12) }
            }
            ZStack {
                RadialGradient(colors: [accent.opacity(0.45), .clear], center: .top, startRadius: 2, endRadius: w * 0.6)
                HStack(spacing: 6) {
                    art(w * 0.2, w * 0.2, RoundedRectangle(cornerRadius: 5)).opacity(0.5)
                    art(w * 0.56, w * 0.56, RoundedRectangle(cornerRadius: 9)).shadow(color: .black.opacity(0.3), radius: 5, y: 4)
                    art(w * 0.2, w * 0.2, RoundedRectangle(cornerRadius: 5)).opacity(0.5)
                }
            }
            .frame(width: w, height: w * 0.66)
            line(w * 0.4, 6, 0.9).frame(maxWidth: .infinity)
            HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in art((w - 10) / 3, (w - 10) / 3, RoundedRectangle(cornerRadius: 5)) } }
        case .chapters:
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text("01").font(.system(size: 30, weight: .thin, design: .serif)).fontDesign(.serif).foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 3) { line(w * 0.2, 3, 0.4); line(w * 0.45, 6, 0.9) }
            }
            art(w, w * 0.62, RoundedRectangle(cornerRadius: 9, style: .continuous))
            line(w * 0.5, 5, 0.8)
            Rectangle().fill(Color.primary.opacity(0.2)).frame(height: 0.75)
            Text("02").font(.system(size: 22, weight: .thin, design: .serif)).fontDesign(.serif).foregroundStyle(accent)
        case .typeset:
            Text("Midnight\nAvenue").font(.system(size: 22, weight: .black, design: .serif)).fontDesign(.serif).lineSpacing(-4)
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 6) {
                    line(w * (row == 0 ? 0.62 : 0.5), row == 0 ? 8 : 6, 0.85)
                    Spacer(minLength: 0)
                    art(w * 0.14, w * 0.14, RoundedRectangle(cornerRadius: 3))
                }
                Rectangle().fill(Color.primary.opacity(0.15)).frame(height: 0.5)
            }
        case .glassGallery:
            ForEach(0..<2, id: \.self) { slab in
                VStack(alignment: .leading, spacing: 5) {
                    line(w * 0.36, 6, 0.9).padding(.leading, 6)
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in art((w - 22) / 3.4, (w - 22) / 3.4, RoundedRectangle(cornerRadius: 5)) } }
                            .padding(.leading, 6)
                    }
                }
                .padding(.vertical, 7)
                .frame(width: w, alignment: .leading)
                .background(GalleryArt(art: art, palette: palette).opacity(0.55).blur(radius: 6))
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .opacity(slab == 0 ? 1 : 0.85)
            }
        case .topPicks:
            title("Home")
            line(w * 0.4, 5, 0.85)
            // Tall picture cards with a tinted foot, then a row of squares.
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { n in
                    VStack(spacing: 0) {
                        art(w * 0.6, w * 0.6, Rectangle())
                        VStack(alignment: .leading, spacing: 3) { line(w * 0.3, 4, 0.9); line(w * 0.4, 4, 0.5) }
                            .frame(width: w * 0.6, height: w * 0.22, alignment: .leading).padding(.leading, 8)
                            .background(GalleryArt(art: art, palette: palette).blur(radius: 6).overlay(Color.black.opacity(0.25)))
                    }
                    .frame(width: w * 0.6)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .frame(width: w, alignment: .leading)
            line(w * 0.36, 5, 0.85)
            HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in art((w - 10) / 3, (w - 10) / 3, RoundedRectangle(cornerRadius: 4)) } }
        case .quickPicks:
            line(w * 0.2, 4, 0.4)
            line(w * 0.46, 7, 0.9)
            // Song rows four to a column, the next column peeking in.
            HStack(alignment: .top, spacing: 8) {
                ForEach(0..<2, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(0..<4, id: \.self) { _ in
                            HStack(spacing: 5) {
                                art(w * 0.13, w * 0.13, RoundedRectangle(cornerRadius: 2))
                                VStack(alignment: .leading, spacing: 3) { line(w * 0.36, 4, 0.85); line(w * 0.24, 3, 0.4) }
                            }
                        }
                    }
                    .frame(width: w * 0.78, alignment: .leading)
                }
            }
            .frame(width: w, alignment: .leading)
            .clipped()
            line(w * 0.4, 6, 0.9)
            HStack(spacing: 5) { ForEach(0..<4, id: \.self) { _ in art((w - 15) / 4, (w - 15) / 4, RoundedRectangle(cornerRadius: 3)) } }
        case .shortcutGrid:
            HStack(spacing: 4) {
                Capsule().fill(accent).frame(width: w * 0.16, height: 12)
                ForEach(0..<2, id: \.self) { _ in Capsule().fill(Color.primary.opacity(0.12)).frame(width: w * 0.22, height: 12) }
            }
            // Eight shortcut tiles two to a row, then big squares.
            ForEach(0..<4, id: \.self) { _ in
                HStack(spacing: 4) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 4) { art(w * 0.12, w * 0.12, Rectangle()); line(w * 0.2, 4, 0.8) }
                            .frame(width: (w - 4) / 2, alignment: .leading)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
            }
            line(w * 0.4, 6, 0.9)
            HStack(spacing: 6) { ForEach(0..<2, id: \.self) { _ in art(w * 0.44, w * 0.44, RoundedRectangle(cornerRadius: 5)) } }
                .frame(width: w, alignment: .leading)
        case .moodGradient:
            ForEach(0..<2, id: \.self) { band in
                VStack(alignment: .leading, spacing: 6) {
                    line(w * 0.5, 8, 0.95)
                    HStack(spacing: 6) {
                        ForEach(0..<2, id: \.self) { _ in art(w * (band == 0 ? 0.56 : 0.4), w * (band == 0 ? 0.56 : 0.4), RoundedRectangle(cornerRadius: 9)) }
                    }
                }
                .padding(8)
                .frame(width: w + 8, alignment: .leading)
                .background(LinearGradient(colors: [RGB(palette.accent).color.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.horizontal, -4)
            }
        case .storyRings:
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { _ in
                    art(w * 0.18, w * 0.18, Circle()).padding(2)
                        .overlay(Circle().strokeBorder(AngularGradient(colors: [accent, .pink, .orange, accent], center: .center), lineWidth: 2))
                }
            }
            line(w * 0.4, 6, 0.9)
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in
                    art(w * 0.56, w * 0.84, RoundedRectangle(cornerRadius: 9))
                        .overlay(alignment: .bottomLeading) { Capsule().fill(.white.opacity(0.9)).frame(width: w * 0.3, height: 5).padding(6) }
                }
            }
            .frame(width: w, alignment: .leading)
            .clipped()
        case .dailyMixTiles:
            line(w * 0.4, 7, 0.9)
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { col in
                        let n = row * 2 + col
                        ZStack(alignment: .topLeading) {
                            [Color.green, .orange, .indigo, .pink][n].opacity(0.85)
                            Text("0\(n + 1)").font(.system(size: 12, weight: .black)).foregroundStyle(.white).padding(4)
                            art(w * 0.26, w * 0.26, RoundedRectangle(cornerRadius: 3)).rotationEffect(.degrees(6))
                                .offset(x: w * 0.19, y: w * 0.14)
                        }
                        .frame(width: (w - 6) / 2, height: w * 0.55)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
        case .magazineCover:
            art(w, w * 1.2, RoundedRectangle(cornerRadius: 4))
                .overlay(alignment: .topLeading) {
                    Text("VELORA").font(.system(size: 20, weight: .black, design: .serif)).foregroundStyle(.white).padding(6)
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) { Capsule().fill(.white).frame(width: w * 0.7, height: 8); Capsule().fill(.white.opacity(0.7)).frame(width: w * 0.4, height: 5) }
                        .padding(8)
                }
            line(w * 0.5, 7, 0.9)
        case .vinylWall:
            let unit = (w - 12) / 3
            HStack(alignment: .top, spacing: 6) {
                sleeve(unit * 2 + 6)
                VStack(spacing: 6) { sleeve(unit); sleeve(unit) }
            }
            HStack(spacing: 6) { ForEach(0..<3, id: \.self) { _ in sleeve(unit) } }
        case .minimalMono:
            line(w * 0.3, 4, 0.4)
            art(w, w * 0.62).grayscale(1)
            Text("midnight avenue").font(.system(size: 15, weight: .light))
            ForEach(0..<3, id: \.self) { _ in
                Rectangle().fill(Color.primary.opacity(0.2)).frame(height: 0.5)
                HStack { line(w * 0.55, 6, 0.6); Spacer(minLength: 0); art(w * 0.12, w * 0.12).grayscale(1) }
            }
        case .neonNight:
            HStack(spacing: 5) {
                Circle().fill(accent).frame(width: 6, height: 6).shadow(color: accent, radius: 4)
                Text("NOW · MIX").font(.system(size: 10, weight: .bold, design: .monospaced))
            }
            art(w, w * 0.62, RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(accent, lineWidth: 1.2))
                .shadow(color: accent.opacity(0.6), radius: 6)
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 5) {
                    Text(String(format: "%02d", row + 2)).font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(accent)
                    art(w * 0.1, w * 0.1, RoundedRectangle(cornerRadius: 2))
                        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(accent.opacity(0.6), lineWidth: 0.6))
                    line(w * 0.45, 4, 0.8)
                }
            }
        }
    }

    private func cassette(_ width: CGFloat) -> some View {
        let h = width * 0.64
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: width * 0.05).fill(Color(white: 0.2))
            art(width * 0.88, h * 0.56, RoundedRectangle(cornerRadius: 2))
                .overlay(alignment: .top) { Rectangle().fill(Color(white: 0.95)).frame(height: h * 0.14) }
                .offset(x: width * 0.06, y: h * 0.07)
            Capsule().fill(Color.black.opacity(0.65)).frame(width: width * 0.46, height: h * 0.2)
                .overlay { HStack(spacing: width * 0.12) { Circle().fill(.white).frame(width: width * 0.09); Circle().fill(.white).frame(width: width * 0.09) } }
                .offset(x: width * 0.27, y: h * 0.68)
        }
        .frame(width: width, height: h)
    }

    private func filmFrame(_ width: CGFloat, _ height: CGFloat) -> some View {
        let holes = HStack(spacing: 0) { ForEach(0..<max(1, Int(width / 9)), id: \.self) { _ in RoundedRectangle(cornerRadius: 1).fill(Color(white: 0.85)).frame(width: 3.5, height: 4).frame(maxWidth: .infinity) } }
        return VStack(spacing: 2) { holes; art(width - 6, height); holes }
            .padding(.vertical, 3)
            .frame(width: width)
            .background(Color(white: 0.06))
    }

    private func ticket(_ width: CGFloat) -> some View {
        HStack(spacing: 6) {
            art(width * 0.2, width * 0.2, RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 3) { line(width * 0.2, 3, 0.9).foregroundStyle(accent); line(width * 0.38, 5); line(width * 0.24, 3, 0.4) }
            Spacer(minLength: 0)
            Rectangle().fill(Color.primary.opacity(0.3)).frame(width: 1)
            line(width * 0.12, 6, 0.9).padding(.horizontal, 6)
        }
        .padding(5)
        .frame(width: width, height: width * 0.3)
        .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(accent.opacity(0.35), lineWidth: 0.7))
    }

    private func framed(_ width: CGFloat, _ height: CGFloat) -> some View {
        art(width - 8, height - 8)
            .padding(3)
            .background(Color(white: 0.95))
            .padding(1)
            .background(Color(white: 0.15))
    }

    private func disc(_ side: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color(white: 0.08))
            Circle().fill(accent).frame(width: side * 0.34, height: side * 0.34)
        }
        .frame(width: side, height: side)
    }

    private func polaroid(_ width: CGFloat) -> some View {
        art(width * 0.88, width * 0.88)
            .padding([.horizontal, .top], width * 0.06)
            .padding(.bottom, width * 0.2)
            .background(Color(white: 0.97))
            .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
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
                    case .dotTurntable, .brutalSlab:
                        if let line = style.line { LinePreview(line: line, page: .player, palette: palette, art: art) }
                    case .processMonitor, .scope, .manPage, .mediaWindow:
                        TerminalPreview(kit: TerminalKit.current(style.terminalLook ?? .matrix), player: true).padding(10)
                    case .lyricsFirst: lyricsPane(w)
                    case .queueFocus: queuePane(w)
                    default: mainPane(w)
                    }
                    Spacer(minLength: 0)
                    if !style.drawsOwnPage { deck }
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
                        Text("1:24").font(.system(size: 22, weight: .light, design: .monospaced)).fontDesign(.monospaced).foregroundStyle(.white)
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

// MARK: - Terminal

/// A miniature terminal screen in a look's own colours: lines of text, and keys for a player.
struct TerminalPreview: View {
    let kit: TerminalKit
    var player = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading).font(.system(size: 10, weight: .bold, design: .monospaced))
            TerminalPanel(kit: kit, title: kit.look == .retro ? "Playing" : nil, padding: 6) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Night Drive").font(.system(size: 9, weight: .bold, design: .monospaced))
                    TerminalSegments(kit: kit, fraction: 0.6, count: 14, height: 5)
                }
            }
            ForEach(Array(["Paper Sky", "Low Tide", "Orchard", "Static", "North"].prefix(player ? 3 : 5).enumerated()), id: \.offset) { i, name in
                Text("\(i + 1)  \(name)").font(.system(size: 9, design: .monospaced)).lineLimit(1)
            }
            if player {
                HStack(spacing: 4) {
                    ForEach(["|<", "PLAY", ">|"], id: \.self) { key in
                        Text(key).font(.system(size: 9, weight: .bold, design: .monospaced))
                            .frame(maxWidth: .infinity, minHeight: 20)
                            .overlay { Rectangle().strokeBorder(kit.ink, lineWidth: 1) }
                    }
                }
            }
        }
        .foregroundStyle(kit.ink)
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kit.screen)
    }

    private var heading: String {
        switch kit.look {
        case .matrix: "velora:~$ _"
        case .amber: "VELORA/AMBER"
        case .cyber: "VELORA//SYS"
        case .unix: "$ velora"
        case .retro: "◆ VELORA"
        case .dos: "C:\\MUSIC>_"
        }
    }
}
