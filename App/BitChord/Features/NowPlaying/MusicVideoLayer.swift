import AVFoundation
import BitChordCore
import StreamResolution
import SwiftUI
import UIKit

// A music video's picture: a second, silent AVPlayer over the cover, held to the audio's clock. The
// audio stays in the playback engine with everything that runs on it; if no picture can be had, the
// cover simply stays. It streams only while the full player is on screen.

enum MusicVideoSync {
    /// Past this the picture jumps to the audio; under it, its rate is nudged.
    static let seekDrift: TimeInterval = 0.5

    enum Correction: Equatable {
        case seek
        case rate(Float)
    }

    /// `drift` is how far the audio is ahead of the picture.
    static func correction(drift: TimeInterval, speed: Float) -> Correction {
        if abs(drift) > seekDrift { return .seek }
        if abs(drift) < 0.04 { return .rate(speed) }
        return .rate(speed * (1 + Float(max(-0.08, min(0.08, drift * 0.4)))))
    }
}

struct MusicVideoLayer: View {
    let videoId: String
    @Environment(PlayerController.self) private var player
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(VideoQuality.key) private var quality = VideoQuality.auto
    @State private var picture: (id: String, url: URL, userAgent: String)?

    var body: some View {
        ZStack {
            if let picture, picture.id == videoId, scenePhase == .active {
                MusicVideoSurface(url: picture.url, userAgent: picture.userAgent, maxHeight: maxHeight,
                                  position: player.position, playing: player.isPlaying, speed: player.speed)
                    // A new quality starts a new picture, even from the same address.
                    .id("\(picture.url.absoluteString)|\(maxHeight)")
            }
        }
        .task(id: "\(videoId)|\(maxHeight)") {
            guard let found = await app.streamResolver.video(videoId, maxHeight: maxHeight), !Task.isCancelled else { return }
            picture = (videoId, found.url, found.userAgent)
        }
        .accessibilityHidden(true)
    }

    private var maxHeight: Int {
        VideoQuality.ceiling(chosen: quality, metered: app.network.status.isMetered != false)
    }
}

private struct MusicVideoSurface: UIViewRepresentable {
    let url: URL
    let userAgent: String
    let maxHeight: Int
    let position: TimeInterval
    let playing: Bool
    let speed: Float

    func makeUIView(context: Context) -> MusicVideoUIView {
        MusicVideoUIView(url: url, userAgent: userAgent, maxHeight: maxHeight)
    }

    func updateUIView(_ view: MusicVideoUIView, context: Context) {
        view.follow(position: position, playing: playing, speed: speed)
    }

    static func dismantleUIView(_ view: MusicVideoUIView, coordinator: ()) {
        view.tearDown()
    }
}

private final class MusicVideoUIView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private let player = AVPlayer()
    private var ready: NSKeyValueObservation?
    private var lastSeek = Date.distantPast

    init(url: URL, userAgent: String, maxHeight: Int) {
        super.init(frame: .zero)
        let asset = AVURLAsset(url: url, options: [AVURLAssetHTTPUserAgentKey: userAgent])
        let item = AVPlayerItem(asset: asset)
        item.preferredMaximumResolution = CGSize(width: maxHeight * 16 / 9, height: maxHeight)
        player.isMuted = true
        player.allowsExternalPlayback = false
        player.audiovisualBackgroundPlaybackPolicy = .pauses
        player.replaceCurrentItem(with: item)
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspect
        // Nothing shows until there is a frame; then black bars cover the cover behind it.
        alpha = 0
        backgroundColor = .black
        isUserInteractionEnabled = false
        ready = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
            let shown = layer.isReadyForDisplay
            DispatchQueue.main.async { self?.alpha = shown ? 1 : 0 }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func follow(position: TimeInterval, playing: Bool, speed: Float) {
        let now = player.currentTime().seconds
        let drift = position - (now.isFinite ? now : 0)
        var rate = speed
        switch MusicVideoSync.correction(drift: drift, speed: speed) {
        case .seek:
            // No second seek while the first is still landing. Aimed a little ahead of the audio.
            if Date().timeIntervalSince(lastSeek) > 1.5 {
                lastSeek = Date()
                let target = CMTime(seconds: position + (playing ? 0.25 : 0), preferredTimescale: 600)
                let slack = CMTime(seconds: 0.1, preferredTimescale: 600)
                player.seek(to: target, toleranceBefore: slack, toleranceAfter: slack)
            }
        case .rate(let nudged):
            rate = nudged
        }
        if playing { player.rate = rate } else { player.pause() }
    }

    func tearDown() {
        ready?.invalidate()
        player.pause()
        player.replaceCurrentItem(with: nil)
    }
}
