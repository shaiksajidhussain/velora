import BitChordCore
import SwiftUI
import Theming

// Gallery miniatures of the design lines, drawn with the same surfaces, lettering and keys as the
// real pages, at full size and scaled down, so a card shows what choosing it gives.

struct LinePreview: View {
    enum Page { case home, player, library }

    let line: DesignLine
    let page: Page
    let palette: ArtworkPalette
    let art: String?

    @Environment(\.appearanceTheme) private var theme

    private static let size = CGSize(width: 240, height: 400)

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / Self.size.width
            VStack(alignment: .leading, spacing: 10) {
                switch page {
                case .home: home
                case .player: player
                case .library: library
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(width: Self.size.width, height: max(proxy.size.height / max(scale, 0.01), 1), alignment: .top)
            .scaleEffect(scale, anchor: .topLeading)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func cover(_ width: CGFloat, _ height: CGFloat, _ corner: CGFloat) -> some View {
        GalleryArt(art: art, palette: palette)
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: line == .brutal ? 0 : corner))
            .overlay { if line == .brutal { Rectangle().strokeBorder(Color.primary, lineWidth: 3) } }
            .grayscale(line.greyscale ? 1 : 0)
    }

    private func bar(_ width: CGFloat, _ opacity: Double = 0.7) -> some View {
        Capsule().fill(Color.primary.opacity(opacity)).frame(width: width, height: 7)
    }

    private func key(_ symbol: String, _ size: CGFloat, primary: Bool = false) -> some View {
        LineKey(line: line, symbol: symbol, label: "", size: size, primary: primary) {}
    }

    private func row(_ position: Int) -> some View {
        HStack(spacing: 8) {
            Text("\(position)").font(.caption.weight(.bold)).foregroundStyle(theme.accentColor)
            cover(30, 30, line == .dot ? 15 : 6)
            VStack(alignment: .leading, spacing: 4) { bar(90); bar(60, 0.35) }
            Spacer(minLength: 0)
        }
        .padding(6)
    }

    private var rows: some View {
        VStack(spacing: 2) { ForEach(1..<4, id: \.self) { row($0) } }
            .padding(4)
            .lineSurface(line)
    }

    @ViewBuilder
    private var home: some View {
        switch line {
        case .dot:
            DotText(text: "VELORA", height: 20)
            cover(188, 92, 16).grayscale(1)
                .overlay(alignment: .bottomTrailing) { Circle().fill(.white).frame(width: 24, height: 24).padding(10) }
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { _ in Color.clear.frame(width: 57, height: 52).lineSurface(line, radius: 12) } }
            HStack(spacing: 10) { cover(34, 34, 8).grayscale(1); bar(80); Spacer(); key("pause.fill", 30) }
                .padding(8).lineSurface(line, radius: 14)
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { _ in cover(57, 57, 10).grayscale(1) } }
        case .brutal:
            line.heading("VELORA*", size: 30)
            Text("PRESS PLAY\nON TODAY").font(.system(size: 26, weight: .black))
                .foregroundStyle(theme.onAccent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).lineSurface(line, fill: theme.accentColor)
            HStack(alignment: .top, spacing: 14) {
                cover(96, 96, 0).padding(8).lineSurface(line)
                VStack(spacing: 12) {
                    Color.clear.frame(height: 48).lineSurface(line, fill: RGB(hex: 0x8AB4FF).color)
                    Color.clear.frame(height: 48).lineSurface(line, fill: RGB(hex: 0xFF8FD0).color)
                }
            }
            .padding(.trailing, 5)
        }
    }

    @ViewBuilder
    private var player: some View {
        switch line {
        case .dot:
            ZStack {
                Circle().fill(Color(white: 0.09))
                cover(90, 90, 45)
                Circle().fill(theme.accentColor).frame(width: 12, height: 12).offset(x: 52)
            }
            .frame(width: 190, height: 190).frame(maxWidth: .infinity)
        case .brutal:
            cover(196, 180, 0).background(Rectangle().fill(Color.primary).offset(x: 8, y: 8))
        }
        line.heading("Night Tram", size: 24)
        Capsule().fill(Color.primary.opacity(0.2)).frame(height: 6)
            .overlay(alignment: .leading) { Capsule().fill(theme.accentColor).frame(width: 90, height: 6) }
        HStack(spacing: 24) {
            key("backward.fill", 44)
            key("pause.fill", 60, primary: true)
            key("forward.fill", 44)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var library: some View {
        line.heading("Library", size: 28)
        if line == .brutal {
            VStack(spacing: 14) {
                ForEach([0x8AB4FF, 0xC6FF3D, 0xFF8FD0, 0x8AB4FF], id: \.self.self) { hex in
                    HStack { Capsule().fill(.black).frame(width: 80, height: 10); Spacer(); cover(46, 46, 0) }
                        .padding(10).lineSurface(line, fill: RGB(hex: UInt32(hex)).color)
                }
            }
            .padding(.trailing, 5)
        } else {
            VStack(spacing: 6) { ForEach(1..<7, id: \.self) { row($0) } }
        }
    }
}
