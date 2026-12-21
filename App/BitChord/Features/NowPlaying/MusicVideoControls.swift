import SwiftUI

// A music video's quality picker and full screen (ports MusicVideoLayout.kt's VideoCornerControls
// and FullscreenVideoPlayer).

/// The picture's quality, kept for the next video too. Auto follows the connection.
enum VideoQuality {
    static let key = "video.maxHeight"
    static let auto = 0
    static let heights = [1080, 720, 480, 360]

    static func label(_ height: Int) -> String {
        switch height {
        case auto: "Auto"
        case 1080: "FullHD"
        case 720: "HD"
        default: "\(height)p"
        }
    }

    /// The tallest picture to ask for: the listener's choice, else FullHD on Wi-Fi and less on
    /// mobile data.
    static func ceiling(chosen: Int, metered: Bool) -> Int {
        chosen == auto ? (metered ? 480 : 1080) : chosen
    }
}

/// The two boxes in the video's top corner.
struct VideoCornerButtons: View {
    let fullscreen: Bool
    let onToggleFullscreen: () -> Void
    @AppStorage(VideoQuality.key) private var quality = VideoQuality.auto

    var body: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("Video quality", selection: $quality) {
                    Text("Auto").tag(VideoQuality.auto)
                    ForEach(VideoQuality.heights, id: \.self) {
                        Text("\(VideoQuality.label($0))  (\($0)p)").tag($0)
                    }
                }
            } label: {
                box(Text(VideoQuality.label(quality)).font(.inter(11, .semibold, relativeTo: .body)).padding(.horizontal, 8))
            }
            .accessibilityLabel("Video quality")
            Button(action: onToggleFullscreen) {
                box(Image(systemName: fullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .bold)))
            }
            .accessibilityLabel(fullscreen ? "Exit full screen" : "Full screen")
        }
        .buttonStyle(.plain)
    }

    private func box(_ content: some View) -> some View {
        content
            .foregroundStyle(.white)
            .frame(minWidth: 32, minHeight: 30)
            .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
    }
}

/// The video over the whole screen, turned on its side while the phone is held upright. A tap
/// brings the controls up; they stand down a few seconds later while it plays.
struct FullscreenVideoView: View {
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var controlsShown = true
    @State private var touches = 0
    @State private var scrubbing: Double?

    var body: some View {
        GeometryReader { proxy in
            let upright = proxy.size.height > proxy.size.width
            let size = upright ? CGSize(width: proxy.size.height, height: proxy.size.width) : proxy.size
            stage
                .frame(width: size.width, height: size.height)
                .rotationEffect(.degrees(upright ? 90 : 0))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task(id: "\(controlsShown)|\(player.isPlaying)|\(touches)") {
            guard controlsShown, player.isPlaying else { return }
            try? await Task.sleep(for: .seconds(3.5))
            if !Task.isCancelled { controlsShown = false }
        }
        // The next track may have no picture to show.
        .onChange(of: player.showsPicture) { _, shows in
            if !shows { dismiss() }
        }
    }

    private var stage: some View {
        ZStack {
            ProgressView().tint(.white)
            if let song = player.currentSong {
                MusicVideoLayer(videoId: song.videoId)
            }
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { controlsShown.toggle() }
            if controlsShown { controls }
        }
        .animation(Motion.fade, value: controlsShown)
    }

    private var controls: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.currentSong?.title ?? "").font(.inter(17, .medium, relativeTo: .body)).lineLimit(1)
                    Text(player.currentSong?.artist ?? "").font(.inter(15, .regular, relativeTo: .subheadline)).opacity(0.7).lineLimit(1)
                }
                Spacer()
                VideoCornerButtons(fullscreen: true) { dismiss() }
            }
            Spacer()
            HStack(spacing: 56) {
                transport("backward.fill", "Previous") { _ = player.previous() }
                transport(player.isPlaying ? "pause.fill" : "play.fill", player.isPlaying ? "Pause" : "Play") {
                    player.togglePlayPause()
                }
                transport("forward.fill", "Next") { _ = player.next() }
            }
            Spacer()
            HStack(spacing: 10) {
                Text(time(scrubbing ?? player.position))
                Slider(value: Binding(get: { scrubbing ?? player.position }, set: { scrubbing = $0 }),
                       in: 0...max(player.duration, 1)) { editing in
                    touches += 1
                    if !editing, let target = scrubbing {
                        player.seek(to: target)
                        scrubbing = nil
                    }
                }
                .tint(.white)
                Text(time(player.duration))
            }
            .font(.inter(12, .regular, relativeTo: .caption).monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 60)
        .padding(.vertical, 22)
        .background(.black.opacity(0.4))
        .onTapGesture { controlsShown = false }
    }

    private func transport(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button {
            touches += 1
            action()
        } label: {
            Image(systemName: symbol).font(.system(size: 34)).frame(width: 56, height: 56)
        }
        .accessibilityLabel(label)
    }

    private func time(_ seconds: Double) -> String {
        let s = seconds.isFinite ? max(Int(seconds), 0) : 0
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
