import VeloraCore
import Foundation

/// One past listen read back from Last.fm or ListenBrainz.
public struct PastListen: Hashable, Sendable {
    public var artist: String
    public var title: String
    public var album: String?
    /// Unix seconds.
    public var listenedAt: Int64
    /// Only ListenBrainz sometimes knows this; Last.fm never sends it.
    public var durationMs: Int64?
}

/// Reads a user's scrobbled history back (the other direction of `LastFMClient.scrobble` and
/// `ListenBrainzClient.submitFinished`), so a reinstall can rebuild Replay from the service.
/// Public read endpoints only: no password, token or session key is ever sent for Last.fm, and
/// ListenBrainz's token is used once to learn the user name.
public enum ListenHistory {
    public static let maxListens = 20_000

    public enum Failure: Error, Equatable, Sendable {
        case missingKey, noUser, badResponse
        case service(String)
    }

    // MARK: Last.fm

    public static func lastfm(
        user: String, apiKey: String, endpoint: String = LastFMConfiguration.defaultEndpoint,
        before: Int64, session: URLSession = VeloraHTTP.session,
        progress: @Sendable (Int) -> Void = { _ in }
    ) async throws -> [PastListen] {
        guard !apiKey.isEmpty else { throw Failure.missingKey }
        guard !user.isEmpty else { throw Failure.noUser }
        var listens: [PastListen] = []
        var page = 1
        var totalPages = 1
        while page <= totalPages, listens.count < maxListens {
            try Task.checkCancellation()
            var c = URLComponents(string: endpoint)
            c?.queryItems = [
                .init(name: "method", value: "user.getrecenttracks"), .init(name: "user", value: user),
                .init(name: "api_key", value: apiKey), .init(name: "format", value: "json"),
                .init(name: "limit", value: "200"), .init(name: "page", value: String(page)),
                .init(name: "to", value: String(before)),
            ]
            guard let url = c?.url else { throw Failure.badResponse }
            var request = URLRequest(url: url)
            request.setValue(LastFMClient.userAgent, forHTTPHeaderField: "User-Agent")
            let (data, _) = try await session.data(for: request)
            guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.badResponse }
            if let message = root["message"] as? String, root["error"] != nil { throw Failure.service(message) }
            guard let recent = root["recenttracks"] as? [String: Any] else { throw Failure.badResponse }
            let attr = recent["@attr"] as? [String: Any]
            totalPages = Int(attr?["totalPages"] as? String ?? "") ?? 1
            let rows: [[String: Any]]
            if let many = recent["track"] as? [[String: Any]] { rows = many }
            else if let one = recent["track"] as? [String: Any] { rows = [one] } else { rows = [] }
            for row in rows {
                // The track playing right now has no date: it is not a finished listen.
                guard let date = row["date"] as? [String: Any], let uts = Int64(date["uts"] as? String ?? ""),
                      let title = row["name"] as? String, !title.isEmpty,
                      let artist = (row["artist"] as? [String: Any])?["#text"] as? String, !artist.isEmpty
                else { continue }
                let album = (row["album"] as? [String: Any])?["#text"] as? String
                listens.append(PastListen(artist: artist, title: title, album: album?.isEmpty == true ? nil : album,
                                          listenedAt: uts, durationMs: nil))
            }
            progress(listens.count)
            page += 1
        }
        return listens
    }

    // MARK: ListenBrainz

    /// The user name a token belongs to, or nil when ListenBrainz rejects it.
    public static func listenBrainzUser(token: String, session: URLSession = VeloraHTTP.session) async -> String? {
        guard let url = URL(string: "https://api.listenbrainz.org/1/validate-token") else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")
        guard let (data, _) = try? await session.data(for: request),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["valid"] as? Bool == true else { return nil }
        return root["user_name"] as? String
    }

    public static func listenBrainz(
        user: String, before: Int64, session: URLSession = VeloraHTTP.session,
        progress: @Sendable (Int) -> Void = { _ in }
    ) async throws -> [PastListen] {
        guard !user.isEmpty else { throw Failure.noUser }
        var listens: [PastListen] = []
        var maxTs = before
        while listens.count < maxListens {
            try Task.checkCancellation()
            var c = URLComponents(string: "https://api.listenbrainz.org/1/user/\(user.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? user)/listens")
            c?.queryItems = [.init(name: "count", value: "1000"), .init(name: "max_ts", value: String(maxTs))]
            guard let url = c?.url else { throw Failure.badResponse }
            let (data, response) = try await session.data(from: url)
            if (response as? HTTPURLResponse)?.statusCode == 404 { throw Failure.noUser }
            guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let payload = root["payload"] as? [String: Any],
                  let rows = payload["listens"] as? [[String: Any]] else { throw Failure.badResponse }
            if rows.isEmpty { break }
            var oldest = maxTs
            for row in rows {
                guard let at = (row["listened_at"] as? NSNumber)?.int64Value,
                      let meta = row["track_metadata"] as? [String: Any],
                      let title = meta["track_name"] as? String, !title.isEmpty,
                      let artist = meta["artist_name"] as? String, !artist.isEmpty else { continue }
                oldest = min(oldest, at)
                let info = meta["additional_info"] as? [String: Any]
                let duration = (info?["duration_ms"] as? NSNumber)?.int64Value
                    ?? (info?["duration"] as? NSNumber).map { $0.int64Value * 1000 }
                let album = meta["release_name"] as? String
                listens.append(PastListen(artist: artist, title: title, album: album?.isEmpty == true ? nil : album,
                                          listenedAt: at, durationMs: duration))
            }
            progress(listens.count)
            if oldest >= maxTs { break }
            maxTs = oldest
        }
        return listens
    }
}
