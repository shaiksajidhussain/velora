import BitChordCore
import SwiftUI

// The Terminal collection's four Now Playing layouts. Each replaces the artwork page and its deck
// with its own, driving the same player: transport, seek, shuffle, repeat, like, and the app's own
// lyrics and queue pages. Nothing is drawn from the audio, and nothing moves but the progress.

extension PlayerStyle {
    var terminalLook: TerminalLook? {
        switch self {
        case .processMonitor: .matrix
        case .scope: .amber
        case .manPage: .unix
        case .mediaWindow: .retro
        default: nil
        }
    }

    var isTerminal: Bool { terminalLook != nil }
}

/// The surface behind a terminal player. Always dark enough for the white status bar and the top
/// strip; Media Window's light windows sit on a dark desk.
struct TerminalPlayerBackdrop: View {
    let look: TerminalLook

    var body: some View {
        let kit = TerminalKit.paired(look)
        ZStack {
            kit.isLight ? RGB(hex: 0x24262B).color : kit.screen
            if kit.options.scanlines { TerminalScanlines() }
        }
        .ignoresSafeArea()
    }
}

struct TerminalPlayer: View {
    let style: PlayerStyle
    let song: Song
    let model: NowPlayingModel

    @Environment(AppModel.self) private var app

    private var player: PlayerController { app.player }

    var body: some View {
        let kit = TerminalKit.paired(style.terminalLook ?? .matrix)
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                switch style {
                case .scope: scope(kit)
                case .manPage: manPage(kit)
                case .mediaWindow: mediaWindow(kit)
                default: processMonitor(kit)
                }
            }
            .padding(.vertical, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(kit.ink)
        .environment(\.colorScheme, kit.scheme)
        .accessibilityIdentifier("nowPlaying.terminal")
    }

    // MARK: Process Monitor

    @ViewBuilder
    private func processMonitor(_ kit: TerminalKit) -> some View {
        Text("player — pid \(player.currentIndex + 101)").font(kit.font(.caption)).foregroundStyle(kit.dim)
        TerminalPanel(kit: kit) {
            HStack(spacing: 12) {
                cover(kit, small: 60, large: 96)
                credits(kit, .title2)
            }
        }
        TerminalSeek(kit: kit, prefix: "time")
        transport(kit)
        extras(kit)
        queue(kit, title: "PID   TITLE", count: 6)
    }

    // MARK: Scope

    @ViewBuilder
    private func scope(_ kit: TerminalKit) -> some View {
        TerminalPanel(kit: kit, title: "SCOPE") {
            // A still pattern made from the song's own name, so each song has its own face.
            HStack(alignment: .center, spacing: 3) {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, height in
                    Rectangle().fill(kit.accent).frame(maxWidth: .infinity).frame(height: height)
                }
            }
            .frame(height: kit.options.artwork == .large ? 120 : 160)
            .accessibilityHidden(true)
        }
        HStack(spacing: 12) {
            cover(kit, small: 56, large: 120)
            credits(kit, .title)
        }
        TerminalSeek(kit: kit, prefix: nil)
        transport(kit)
        extras(kit)
    }

    private var bars: [CGFloat] {
        var seed = song.videoId.unicodeScalars.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1.value) }
        return (0..<32).map { _ in
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return CGFloat(10 + (seed >> 40) % 100)
        }
    }

    // MARK: Man Page

    @ViewBuilder
    private func manPage(_ kit: TerminalKit) -> some View {
        Text("\(terminalSlug(song.title).uppercased())(1)").font(kit.font(.caption)).foregroundStyle(kit.dim)
        section(kit, "NAME") {
            credits(kit, .title2)
        }
        if kit.options.artwork != .hidden {
            cover(kit, small: 96, large: 200).padding(.leading, 24)
        }
        section(kit, "SYNOPSIS") {
            Text("length: \(terminalTime(player.duration))\ntrack: \(player.currentIndex + 1) of \(player.songs.count)")
                .font(kit.font(.footnote)).foregroundStyle(kit.dim)
        }
        section(kit, "LYRICS") {
            Button("read the lyrics →") { openLyrics() }
                .font(kit.font(.subheadline, .semibold))
                .foregroundStyle(kit.accent)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
        }
        TerminalSeek(kit: kit, prefix: nil)
        transport(kit)
        extras(kit)
        queue(kit, title: "SEE ALSO", count: 3)
    }

    private func section<C: View>(_ kit: TerminalKit, _ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(kit.font(.footnote, .bold)).accessibilityAddTraits(.isHeader)
            content().padding(.leading, 24)
        }
    }

    // MARK: Media Window

    @ViewBuilder
    private func mediaWindow(_ kit: TerminalKit) -> some View {
        VStack(spacing: 18) {
            TerminalPanel(kit: kit, title: "Media Player") {
                VStack(spacing: 12) {
                    cover(kit, small: 150, large: 250)
                    credits(kit, .title3)
                    TerminalSeek(kit: kit, prefix: nil)
                    transport(kit)
                    extras(kit)
                }
                .frame(maxWidth: .infinity)
            }
            TerminalPanel(kit: kit, title: "Up Next", padding: 8) {
                queue(kit, title: nil, count: 3)
            }
        }
        .padding(.trailing, 4)
        .background(Color.clear)
    }

    // MARK: Pieces

    @ViewBuilder
    private func cover(_ kit: TerminalKit, small: CGFloat, large: CGFloat) -> some View {
        if kit.options.artwork != .hidden {
            let side = kit.options.artwork == .large ? large : small
            // The slot is where the artwork flies from and to as the player closes and opens.
            TerminalCover(kit: kit, url: song.thumbnailUrl, pixels: ArtworkSize.header).frame(width: side, height: side)
                .artworkSlot(.card)
        }
    }

    private func credits(_ kit: TerminalKit, _ size: Font.TextStyle) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(song.title).font(kit.font(size, .bold)).lineLimit(2).accessibilityIdentifier("nowPlaying.title")
            Text(song.artist).font(kit.font(.subheadline)).foregroundStyle(kit.dim).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func transport(_ kit: TerminalKit) -> some View {
        HStack(spacing: 10) {
            TerminalKey(kit: kit, text: "|◀◀", label: "Previous", height: 56) { _ = player.previous() }
            TerminalKey(kit: kit, text: player.playWhenReady ? "PAUSE" : "▶ PLAY", label: player.playWhenReady ? "Pause" : "Play",
                        filled: true, height: 56) { player.togglePlayPause() }
            TerminalKey(kit: kit, text: "▶▶|", label: "Next", height: 56) { _ = player.next() }
        }
        .disabled(player.controlsLocked)
        .opacity(player.controlsLocked ? 0.4 : 1)
    }

    private func extras(_ kit: TerminalKit) -> some View {
        let liked = player.likeStatus(of: song) == .like
        let repeating = player.repeatMode
        return HStack(spacing: 6) {
            TerminalKey(kit: kit, text: "shuf", label: player.shuffleEnabled ? "Shuffle, on" : "Shuffle",
                        filled: player.shuffleEnabled) { player.toggleShuffle() }
            TerminalKey(kit: kit, text: repeating == .one ? "rep1" : "rept", label: "Repeat",
                        filled: repeating != .off) { player.cycleRepeatMode() }
            TerminalKey(kit: kit, text: liked ? "♥" : "♡", label: liked ? "Remove like" : "Like", filled: liked) { _ = player.toggleLike() }
            TerminalKey(kit: kit, text: "lyr", label: "Lyrics") { openLyrics() }
            TerminalKey(kit: kit, text: "list", label: "Queue") {
                withAnimation(NowPlayingMotion.collapse) { model.panes.openQueue() }
            }
        }
    }

    private func openLyrics() {
        withAnimation(NowPlayingMotion.collapse) { model.panes.openLyrics() }
    }

    /// The songs after this one; a tap jumps to it.
    @ViewBuilder
    private func queue(_ kit: TerminalKit, title: String?, count: Int) -> some View {
        let songs = player.songs
        let start = player.currentIndex + 1
        if start < songs.count {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    Text(title).font(kit.font(.caption, .bold)).foregroundStyle(kit.dim).padding(.bottom, 4)
                }
                ForEach(start..<min(start + count, songs.count), id: \.self) { index in
                    Button { _ = player.jump(to: index) } label: {
                        HStack(spacing: 10) {
                            Text("\(index + 101)").font(kit.font(.caption)).foregroundStyle(kit.dim)
                            Text(songs[index].title).font(kit.font(.footnote)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: max(kit.rowHeight - 8, 36))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(player.controlsLocked)
                    .accessibilityLabel("Play \(songs[index].title)")
                }
            }
        }
    }
}

/// A segmented seek bar: tap or drag to move, and VoiceOver can step it.
struct TerminalSeek: View {
    let kit: TerminalKit
    let prefix: String?

    @Environment(AppModel.self) private var app
    @State private var dragged: Double?

    var body: some View {
        let player = app.player
        let duration = max(player.duration, 0)
        let fraction = dragged ?? (duration > 0 ? min(player.position / duration, 1) : 0)
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                if let prefix { Text(prefix).font(kit.font(.caption)).foregroundStyle(kit.dim) }
                GeometryReader { proxy in
                    TerminalSegments(kit: kit, fraction: fraction, count: 28, height: 14)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { value in dragged = min(max(value.location.x / max(proxy.size.width, 1), 0), 1) }
                            .onEnded { _ in
                                if let dragged, duration > 0 { player.seek(to: dragged * duration) }
                                dragged = nil
                            })
                }
                .frame(height: 32)
            }
            HStack {
                Text(terminalTime(fraction * duration))
                Spacer()
                Text("-" + terminalTime(duration - fraction * duration))
            }
            .font(kit.font(.caption))
            .foregroundStyle(kit.dim)
        }
        .disabled(player.controlsLocked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(terminalTime(fraction * duration)) of \(terminalTime(duration))")
        .accessibilityAdjustableAction { direction in
            let step: Double = direction == .increment ? 15 : -15
            player.seek(to: min(max(player.position + step, 0), duration))
        }
    }
}
