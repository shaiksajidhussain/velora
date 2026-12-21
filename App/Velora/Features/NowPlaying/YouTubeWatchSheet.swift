import SwiftUI
import UIKit
import WebKit

// Watching a video or episode in YouTube's own embedded player (the official IFrame embed). It plays
// inside YouTube's player with YouTube's controls: it is not tied to VELORA's audio engine, queue or
// lock-screen controls, and whether a video may be embedded is YouTube's (and its owner's) decision.
// VELORA's own playback is paused while this is open, so the two never play at once.

enum YouTubeEmbed {
    /// A YouTube video id: eleven letters, digits, "-" and "_". Anything else is not embedded.
    static func isVideoId(_ id: String) -> Bool {
        id.count == 11 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    static func embedURL(videoId: String, startSeconds: Int) -> URL? {
        guard isVideoId(videoId) else { return nil }
        var parts = URLComponents(string: "https://www.youtube.com/embed/\(videoId)")
        parts?.queryItems = [
            URLQueryItem(name: "playsinline", value: "1"),
            URLQueryItem(name: "autoplay", value: "1"),
            URLQueryItem(name: "rel", value: "0"),
            URLQueryItem(name: "start", value: String(max(0, startSeconds))),
        ]
        return parts?.url
    }

    static func watchURL(videoId: String) -> URL? {
        isVideoId(videoId) ? URL(string: "https://www.youtube.com/watch?v=\(videoId)") : nil
    }
}

struct YouTubeWatchSheet: View {
    let videoId: String
    let title: String
    let startSeconds: Int

    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.inter(17, .medium, relativeTo: .body)).lineLimit(1)
                Spacer()
                Button("Done") { dismiss() }.fontWeight(.semibold)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            if let url = YouTubeEmbed.embedURL(videoId: videoId, startSeconds: startSeconds) {
                YouTubeEmbedView(url: url)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .background(.black)
            }
            Text("Plays in YouTube's own player, separate from VELORA's playback.")
                .font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, 24).padding(.top, 14)
            if let watch = YouTubeEmbed.watchURL(videoId: videoId) {
                Button("Open in YouTube") { openURL(watch) }
                    .buttonStyle(.bordered).padding(.top, 12)
            }
            Spacer()
        }
        .onAppear { player.pause() }
    }
}

private struct YouTubeEmbedView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        // The embed in a page of its own, so YouTube sees a normal embedding page.
        let html = """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body{margin:0;height:100%;background:#000}iframe{border:0;width:100%;height:100%}</style></head>
        <body><iframe src="\(url.absoluteString)" allow="autoplay; encrypted-media; picture-in-picture; fullscreen" allowfullscreen></iframe></body></html>
        """
        web.loadHTMLString(html, baseURL: URL(string: "https://www.youtube.com"))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}
}
