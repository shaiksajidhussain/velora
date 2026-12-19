import BitChordCore
import Foundation

/// Spotify's Canvas through artwork.boidu.dev's public `/canvas` endpoint (Android: `BoiduCanvas`).
///
/// The service is open and documented for clients — no account, no key — and finds the track on
/// its own side, so this app needs no Spotify session of its own for it. The answer is
/// `{ trackId, videoUrl }`: `videoUrl` is a direct portrait MP4 on Spotify's CDN, played from
/// here (the service never proxies video); null means the track has no canvas, and an `error`
/// means no track matched. All three are simply "none".
///
/// What it sends: the song title, artist and album — catalogue text, no identifiers of the
/// listener. The service asks to be called gently and its answers cached, which the repository's
/// own cache (misses included) already does.
public struct BoiduCanvas: Sendable {
    static let endpoint = "https://artwork.boidu.dev/canvas"

    private let http: CanvasHTTP

    public init(session: URLSession = BitChordHTTP.session) {
        http = CanvasHTTP(session: session)
    }

    public func search(title: String, artist: String, album: String?) async -> CanvasArtwork? {
        var query: [(String, String)] = [("s", title), ("a", artist)]
        if let album, !album.isBlankForCanvas { query.append(("al", album)) }
        guard let url = CanvasURL.make(Self.endpoint, query),
              let body = await http.get(url, headers: ["User-Agent": CanvasHTTP.userAgent]),
              let root = CanvasJSON.parse(body)?.object,
              let video = root["videoUrl"]?.string, video.hasPrefix("https://")
        else { return nil }
        canvasLogDebug("BoiduCanvas: canvas for '\(title)' by '\(artist)'")
        // The service matched the track itself; echoing the ask lets the repository's own check pass.
        return CanvasArtwork(url: video, title: title, artist: artist, album: album, source: .spotify)
    }

    /// The service finds songs, not releases.
    public func searchAlbum(album: String, artist: String) async -> CanvasArtwork? { nil }
}
