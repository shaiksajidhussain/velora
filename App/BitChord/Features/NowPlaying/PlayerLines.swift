import BitChordCore
import SwiftUI

// The eight design lines' Now Playing pages. Each replaces the artwork page and its deck with its
// own, driving the same player: transport, seek, shuffle, repeat, like, and the app's lyrics and
// queue pages. Nothing is drawn from the audio, and nothing moves but the progress.

extension PlayerStyle {
    var line: DesignLine? { DesignLine.allCases.first { $0.player == self } }

    /// The layout has its own cover and controls on its main page.
    var drawsOwnPage: Bool { line != nil || self == .arc }
}

/// A line player's page in the theme's own colours. The top stays dark for the white status bar and
/// the top strip, and the lyrics and queue pages keep the player's usual black.
struct LinePlayerBackdrop: View {
    let line: DesignLine
    let main: Bool
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        // The same page behind the artwork, the lyrics and the queue.
        ZStack(alignment: .top) {
            let dark = theme.followsSystem || theme.isDark
            theme.followsSystem ? Color.black : theme.canvasColor
            LineBackdrop(line: line, accent: theme.accentColor, dark: dark)
            LinearGradient(stops: [.init(color: .black.opacity(0.8), location: 0), .init(color: .black.opacity(0.6), location: 0.7),
                                   .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 124)
        }
        .ignoresSafeArea()
    }
}

struct LinePlayer: View {
    let line: DesignLine
    let song: Song
    let model: NowPlayingModel

    @Environment(AppModel.self) private var app
    @Environment(\.appearanceTheme) private var theme

    private var player: PlayerController { app.player }

    var body: some View {
        GeometryReader { proxy in
            let content = VStack(spacing: 16) {
                page(min(proxy.size.width, 420), height: proxy.size.height)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            // A scroll view takes the drag that pulls the player down, so there is one only for a
            // page too tall for the screen.
            ViewThatFits(in: .vertical) {
                content.frame(maxHeight: .infinity)
                ScrollView(.vertical, showsIndicators: false) { content }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        // The theme's scheme, not the player's forced dark: a light theme needs dark ink.
        .foregroundStyle(Color.primary)
        .environment(\.colorScheme, theme.followsSystem || theme.isDark ? .dark : .light)
        .accessibilityIdentifier("nowPlaying.line")
    }

    @ViewBuilder
    private func page(_ width: CGFloat, height: CGFloat) -> some View {
        // The cover gives way first on a short screen, so the controls stay in reach.
        let art = max(min(width - 24, height - 300), 150)
        switch line {
        case .dot: dot(art)
        case .brutal: brutal(art)
        }
    }

    // MARK: Pieces

    /// The slot the artwork flies from and to as the player closes and opens.
    private func cover(width: CGFloat, height: CGFloat, corner: CGFloat) -> some View {
        LineCover(line: line, url: song.thumbnailUrl, corner: corner, pixels: ArtworkSize.header)
            .frame(width: width, height: height)
            .artworkSlot(.card)
    }

    private func credits(_ size: CGFloat, alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            line.heading(song.title, size: size).accessibilityIdentifier("nowPlaying.title")
            Text(song.artist).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .center)
    }

    private var liked: Bool { player.likeStatus(of: song) == .like }

    private func like(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: liked ? "heart.fill" : "heart", label: liked ? "Remove like" : "Like", size: size, active: liked) {
            Haptics.shared.play(liked ? .toggleOff : .toggleOn)
            _ = player.toggleLike()
        }
    }

    private func shuffle(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: "shuffle", label: "Shuffle", size: size, active: player.shuffleEnabled) { player.toggleShuffle() }
    }

    private func repeatKey(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: player.repeatMode == .one ? "repeat.1" : "repeat", label: "Repeat", size: size,
                active: player.repeatMode != .off) { player.cycleRepeatMode() }
    }

    private func previous(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: "backward.fill", label: "Previous", size: size) { _ = player.previous() }
            .disabled(player.controlsLocked)
    }

    private func next(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: "forward.fill", label: "Next", size: size) { _ = player.next() }
            .disabled(player.controlsLocked)
    }

    private func playPause(_ size: CGFloat) -> some View {
        LineKey(line: line, symbol: player.playWhenReady ? "pause.fill" : "play.fill", label: player.playWhenReady ? "Pause" : "Play",
                size: size, primary: true) { player.togglePlayPause() }
            .disabled(player.controlsLocked)
    }

    private func transport(main: CGFloat, side: CGFloat, spacing: CGFloat = 18) -> some View {
        HStack(spacing: spacing) {
            previous(side)
            playPause(main)
            next(side)
        }
    }

    private func pages() -> some View {
        HStack(spacing: 24) {
            Button { openLyrics() } label: { Label("Lyrics", systemImage: "quote.bubble").frame(minHeight: 44) }
            Button {
                withAnimation(NowPlayingMotion.collapse) { model.panes.openQueue() }
            } label: { Label("Queue", systemImage: "list.bullet").frame(minHeight: 44) }
            // Listen together, from the player: the player closes and the Jam page opens.
            Button {
                app.router.nowPlaying.close()
                app.router.open(.listenTogether)
            } label: { Label("Jam", systemImage: AppSymbol.listenTogether).frame(minHeight: 44) }
        }
        .font(.inter(13, .medium, relativeTo: .footnote))
        .buttonStyle(.plain)
    }

    private func openLyrics() {
        withAnimation(NowPlayingMotion.collapse) { model.panes.openLyrics() }
    }

    private var upNext: String? {
        let index = player.currentIndex + 1
        return player.songs.indices.contains(index) ? player.songs[index].title : nil
    }

    // MARK: Dot Matrix: a turntable with a red stylus

    @ViewBuilder
    private func dot(_ side: CGFloat) -> some View {
        DotText(text: "NOW SPINNING", height: 20).frame(maxWidth: .infinity, alignment: .leading)
        ZStack {
            Circle().fill(Color(white: 0.09))
            ForEach(1..<9, id: \.self) { ring in
                Circle().strokeBorder(.white.opacity(0.08), lineWidth: 1).padding(CGFloat(ring) * side * 0.028)
            }
            cover(width: side * 0.46, height: side * 0.46, corner: side * 0.23)
            Capsule().fill(Color.primary).frame(width: 7, height: side * 0.46)
                .rotationEffect(.degrees(28))
                .offset(x: side * 0.36, y: -side * 0.2)
                .accessibilityHidden(true)
            Circle().fill(theme.accentColor).frame(width: 18, height: 18).offset(x: side * 0.26, y: 0).accessibilityHidden(true)
        }
        .frame(width: side, height: side)
        HStack {
            credits(30)
            like(48)
        }
        LineSeek(line: line)
        HStack(spacing: 10) {
            shuffle(44)
            transport(main: 84, side: 60, spacing: 10)
            repeatKey(44)
        }
        pages()
    }

    // MARK: Neo Brutalism: slab keys under a boxed cover

    @ViewBuilder
    private func brutal(_ side: CGFloat) -> some View {
        HStack {
            Text("NOW PLAYING").font(.inter(17, .bold, relativeTo: .body))
            Spacer()
            Text("\(player.currentIndex + 1)/\(player.songs.count)").fontWeight(.bold).padding(.horizontal, 10).padding(.vertical, 4)
                .overlay(Rectangle().strokeBorder(Color.primary, lineWidth: 3))
        }
        cover(width: side * 0.94, height: side * 0.86, corner: 0)
            .background(Rectangle().fill(Color.primary).offset(x: 10, y: 10))
        credits(36).padding(.top, 8)
        LineSeek(line: line)
        HStack(spacing: 14) {
            slab("backward.fill", "Previous", fill: theme.elevatedColor, ink: .primary) { _ = player.previous() }
            slab(player.playWhenReady ? "pause.fill" : "play.fill", player.playWhenReady ? "Pause" : "Play",
                 fill: theme.accentColor, ink: theme.onAccent) { player.togglePlayPause() }
            slab("forward.fill", "Next", fill: theme.elevatedColor, ink: .primary) { _ = player.next() }
        }
        .padding(.trailing, 5)
        HStack(spacing: 24) {
            shuffle(46)
            like(46)
            repeatKey(46)
        }
        pages()
    }

    private func slab(_ symbol: String, _ label: String, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 26, weight: .black)).foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: 70)
                .lineSurface(.brutal, fill: fill)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(player.controlsLocked)
        .accessibilityLabel(label)
    }

}
