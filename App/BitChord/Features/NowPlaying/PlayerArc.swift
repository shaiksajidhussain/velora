import BitChordCore
import Lyrics
import SwiftUI

// Arc: a big cover cut by a curve, the seek line running along the cut a little way below it, the
// synced lyrics in the middle, the title low on the left and a column of pill keys on the right.
// The page draws the same player (transport, seek, like, lyrics and queue) as every other layout;
// songs blur in as they change.

/// The cover's lower edge: straight down the right side to two thirds, then a long curve to the left corner.
struct ArcCoverShape: Shape {
    static let rightDrop: CGFloat = 0.66

    static func edge(_ t: CGFloat, in rect: CGRect) -> CGPoint {
        let w = rect.width, h = rect.height
        let p0 = CGPoint(x: 0, y: h), p1 = CGPoint(x: w * 0.34, y: h)
        let p2 = CGPoint(x: w * 0.78, y: h * 0.96), p3 = CGPoint(x: w, y: h * rightDrop)
        let u = 1 - t
        return CGPoint(
            x: u * u * u * p0.x + 3 * u * u * t * p1.x + 3 * u * t * t * p2.x + t * t * t * p3.x,
            y: u * u * u * p0.y + 3 * u * u * t * p1.y + 3 * u * t * t * p2.y + t * t * t * p3.y
        )
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * Self.rightDrop))
        path.addCurve(to: CGPoint(x: 0, y: rect.height),
                      control1: CGPoint(x: rect.width * 0.78, y: rect.height * 0.96),
                      control2: CGPoint(x: rect.width * 0.34, y: rect.height))
        path.closeSubpath()
        return path
    }

    /// The cover's edge pushed `gap` points outward along its normal, left to right.
    static func seekPoints(in rect: CGRect, gap: CGFloat, steps: Int = 64) -> [CGPoint] {
        (0...steps).map { i in
            let t = 0.07 + 0.86 * CGFloat(i) / CGFloat(steps)
            let c = edge(t, in: rect)
            let a = edge(min(t + 0.01, 1), in: rect), b = edge(max(t - 0.01, 0), in: rect)
            let tx = a.x - b.x, ty = a.y - b.y
            let len = max((tx * tx + ty * ty).squareRoot(), 0.0001)
            return CGPoint(x: c.x + (-ty / len) * gap, y: c.y + (tx / len) * gap)
        }
    }
}

struct ArcPlayer: View {
    let song: Song
    let image: UIImage?
    let model: NowPlayingModel

    @Environment(AppModel.self) private var app
    @State private var dragged: Double?

    private var player: PlayerController { app.player }
    private var liked: Bool { player.likeStatus(of: song) == .like }

    var body: some View {
        GeometryReader { proxy in
            // The cover runs up under the top strip: the page sits below it, so reach back to the screen's top.
            let top = max(proxy.frame(in: .global).minY, 0)
            let w = proxy.size.width
            let coverH = (proxy.size.height + top) * 0.54
            ZStack(alignment: .topLeading) {
                footer(height: proxy.size.height)
                pills(height: proxy.size.height)
            }
            .frame(width: w, height: proxy.size.height, alignment: .topLeading)
            // The layers behind take no room of their own: they reach up under the top strip.
            .background(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    wash(w: w, height: proxy.size.height + top + 140, top: top)
                    cover(w: w, height: coverH, top: top)
                    seek(w: w, coverH: coverH, top: top)
                    lyrics(w: w, coverH: coverH, top: top, height: proxy.size.height)
                }
            }
        }
        .foregroundStyle(.white)
        .accessibilityIdentifier("nowPlaying.arc")
    }

    // MARK: Layers

    private func wash(w: CGFloat, height: CGFloat, top: CGFloat) -> some View {
        ZStack {
            Color.black
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: w, height: height).scaleEffect(1.5).blur(radius: 60).opacity(0.5)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
        }
        .frame(width: w, height: height)
        .clipped()
        .offset(y: -top)
        .songChangeBlur(song.videoId, radius: 22, rise: 0)
    }

    private func cover(w: CGFloat, height: CGFloat, top: CGFloat) -> some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color(white: 0.12)
            }
        }
        .frame(width: w, height: height)
        .clipShape(ArcCoverShape())
        .offset(y: -top)
        .songChangeBlur(song.videoId, radius: 28, rise: 12)
        .accessibilityHidden(true)
    }

    private func seek(w: CGFloat, coverH: CGFloat, top: CGFloat) -> some View {
        let duration = max(player.duration, 0)
        let fraction = dragged ?? (duration > 0 ? min(player.position / duration, 1) : 0)
        let rect = CGRect(x: 0, y: 0, width: w, height: coverH)
        let points = ArcCoverShape.seekPoints(in: rect, gap: 26)
        let upTo = max(Int(fraction * Double(points.count - 1)), 0)
        let line = Path { p in
            guard let first = points.first else { return }
            p.move(to: first)
            points.dropFirst().forEach { p.addLine(to: $0) }
        }
        let played = Path { p in
            guard let first = points.first else { return }
            p.move(to: first)
            points[0...upTo].dropFirst().forEach { p.addLine(to: $0) }
        }
        let thumb = points[min(upTo, points.count - 1)]
        return ZStack(alignment: .topLeading) {
            line.stroke(.white.opacity(0.3), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            played.stroke(.white, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            Circle().fill(.white).frame(width: 18, height: 18).position(thumb)
            Text(LineSeek.time(fraction * duration)).font(.inter(13, .regular, relativeTo: .footnote).monospacedDigit())
                .position(x: (points.first?.x ?? 0) + 24, y: (points.first?.y ?? 0) + 22)
            Text(LineSeek.time(duration)).font(.inter(13, .regular, relativeTo: .footnote).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
                .position(x: (points.last?.x ?? w) - 22, y: (points.last?.y ?? 0) - 18)
        }
        .frame(width: w, height: coverH + 70, alignment: .topLeading)
        // Only a touch near the line scrubs; a drag anywhere else is the player's own (pull down to close).
        .contentShape(SeekHit(points: points, reach: 30))
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !player.controlsLocked, let first = points.first, let last = points.last else { return }
                dragged = min(max(Double((value.location.x - first.x) / max(last.x - first.x, 1)), 0), 1)
            }
            .onEnded { _ in
                if let dragged, duration > 0 { player.seek(to: dragged * duration) }
                dragged = nil
            })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(LineSeek.time(fraction * duration)) of \(LineSeek.time(duration))")
        .accessibilityAdjustableAction { direction in
            let step: Double = direction == .increment ? 15 : -15
            player.seek(to: min(max(player.position + step, 0), duration))
        }
        .offset(y: -top)
    }

    private func lyrics(w: CGFloat, coverH: CGFloat, top: CGFloat, height: CGFloat) -> some View {
        let start = coverH - top + 64
        return ArcLyricLines(lines: model.lyrics.lines ?? [], looking: !model.lyrics.isChecked)
            .frame(width: max(w - 110, 0), height: max(height - start - 170, 0), alignment: .leading)
            .offset(x: 24, y: start)
    }

    private func footer(height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 22) {
                Button { withAnimation(NowPlayingMotion.collapse) { model.panes.openLyrics() } } label: { Text("Lyrics") }
                Button { withAnimation(NowPlayingMotion.collapse) { model.panes.openQueue() } } label: { Text("Queue") }
                Button {
                    app.router.nowPlaying.close()
                    app.router.open(.listenTogether)
                } label: { Text("Jam") }
            }
            .font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.white.opacity(0.8)).buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(song.artist).font(.inter(20, .regular, relativeTo: .title3)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                Text(song.title).font(.inter(34, .medium, relativeTo: .body)).tracking(-0.8).lineLimit(2)
                    .accessibilityIdentifier("nowPlaying.title")
            }
            .songChangeBlur(song.videoId)
        }
        .padding(.leading, 24).padding(.trailing, 110).padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private func pills(height: CGFloat) -> some View {
        VStack(spacing: 12) {
            pill(liked ? "heart.fill" : "heart", liked ? "Remove like" : "Like", active: liked) {
                Haptics.shared.play(liked ? .toggleOff : .toggleOn)
                _ = player.toggleLike()
            }
            pill("backward.fill", "Previous") { _ = player.previous() }
            pill(player.playWhenReady ? "pause.fill" : "play.fill", player.playWhenReady ? "Pause" : "Play") { player.togglePlayPause() }
            pill("forward.fill", "Next") { _ = player.next() }
        }
        .padding(.trailing, 20).padding(.bottom, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    private func pill(_ symbol: String, _ label: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold))
                .frame(width: 66, height: 48)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(active ? 0.34 : 0.18)))
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(ArcPressStyle())
        .disabled(player.controlsLocked && symbol != "heart" && symbol != "heart.fill")
        .accessibilityLabel(label)
    }
}

/// The area around the seek line that takes a scrub.
private struct SeekHit: Shape {
    let points: [CGPoint]
    let reach: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for p in points { path.addEllipse(in: CGRect(x: p.x - reach, y: p.y - reach, width: reach * 2, height: reach * 2)) }
        return path
    }
}

/// A key that sinks a little under the finger on a quick spring.
struct ArcPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .blur(radius: configuration.isPressed ? 1.2 : 0)
            .animation(Motion.lively, value: configuration.isPressed)
    }
}

/// The lines around the one being sung: the last, this one big, then the next two. Tapping a line
/// jumps to it. Dimmer and softer the further from the sung line.
private struct ArcLyricLines: View {
    let lines: [LyricLine]
    let looking: Bool

    @Environment(AppModel.self) private var app

    var body: some View {
        let player = app.player
        let position = Int(max(player.position, 0) * 1_000)
        let synced = lines.contains { $0.timeMs > 0 }
        let active = synced ? (lines.lastIndex { $0.timeMs <= position } ?? -1) : 0
        let window = Array(max(active, 0)...max(min(active + 2, lines.count - 1), 0))
        VStack(alignment: .leading, spacing: 14) {
            if lines.isEmpty {
                Text(looking ? "Finding lyrics…" : "No lyrics for this song")
                    .font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.white.opacity(0.5))
            } else {
                ForEach(window, id: \.self) { i in
                    let distance = i - max(active, 0)
                    Text(lines[i].text)
                        .font(.system(size: distance == 0 ? 34 : 28, weight: .bold))
                        .lineLimit(distance == 0 ? 3 : 2)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(.white.opacity(distance == 0 ? 1 : 0.42))
                        .shadow(color: .white.opacity(distance == 0 ? 0.45 : 0), radius: 10)
                        .blur(radius: CGFloat(distance) * 1.4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture { if synced { player.seek(to: Double(lines[i].timeMs) / 1_000) } }
                        .transition(.opacity.combined(with: .offset(y: 14)).combined(with: .scale(scale: 0.96, anchor: .leading)))
                }
            }
        }
        .animation(Motion.emphasized, value: active)
        .frame(maxHeight: .infinity, alignment: .center)
        .accessibilityIdentifier("nowPlaying.arc.lyrics")
    }
}
