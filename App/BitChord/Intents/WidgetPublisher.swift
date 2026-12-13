import BitChordCore
import CryptoKit
import Foundation
import UIKit
import WidgetKit

/// Writes what the themed, Library and Monthly Pulse widgets draw into the App Group.
@MainActor
final class WidgetPublisher {
    static let shared = WidgetPublisher()
    /// The home feed's daily mixes, once it has loaded this launch.
    private var mixes: [ShelfItem]?
    private var running: Task<Void, Never>?

    func noteMixes(_ items: [ShelfItem], model: AppModel) {
        guard items != mixes else { return }
        mixes = items
        publish(model)
    }

    static func style(of appearance: AppearanceStore) -> WidgetStyle {
        let line = ThemeID.lineThemes[appearance.activeTheme]
            ?? appearance.homeStyle.line?.themes.first.flatMap { ThemeID.lineThemes[$0] }
        guard let line else {
            var plain = WidgetStyle.plain
            plain.accent = UInt32(appearance.resolvedTheme.accent.hexString.filter(\.isHexDigit), radix: 16) ?? plain.accent
            return plain
        }
        return WidgetStyle(line: line.line.rawValue, canvas: line.canvas, elevated: line.elevated, accent: line.accent, light: line.light)
    }

    func publish(_ model: AppModel) {
        let styleChanged = WidgetStore.save(Self.style(of: AppearanceStore.shared), WidgetStyle.defaultsKey)
        let stats = model.replayStats
        let downloads = model.downloadLibrary.records.count
        let mixes = self.mixes
        running?.cancel()
        // Going to the background: ask for the time to finish.
        let background = UIApplication.shared.beginBackgroundTask()
        running = Task {
            defer { UIApplication.shared.endBackgroundTask(background) }
            let summary = await Task.detached(priority: .utility) { stats.summary(for: .thisMonth) }.value
            var library = WidgetStore.library
            library.downloadCount = downloads
            library.month = WidgetLibrary.monthKey()
            library.minutes = summary.minutes
            library.plays = summary.totalPlays
            library.topArtist = summary.artists.first?.title
            var tracks: [WidgetLibrary.Track] = []
            for ranked in summary.songs.prefix(4) {
                let song = ranked.song
                tracks.append(.init(videoId: song.videoId, title: song.title, artist: song.artist,
                                    artworkFileName: await Self.saveCover(song.artworkAt(ArtworkSize.row))))
            }
            library.topTracks = tracks
            if let mixes {
                var saved: [WidgetLibrary.Mix] = []
                for item in mixes.prefix(4) {
                    guard let link = Self.link(to: item) else { continue }
                    saved.append(.init(title: item.title, link: link, artworkFileName: await Self.saveCover(item.thumbnailUrl)))
                }
                library.mixes = saved
            }
            guard !Task.isCancelled else { return }
            let libraryChanged = WidgetStore.save(library, WidgetLibrary.defaultsKey)
            Self.removeUnusedCovers(keeping: library)
            if styleChanged || libraryChanged { WidgetCenter.shared.reloadAllTimelines() }
        }
    }

    nonisolated static func link(to item: ShelfItem) -> URL? {
        var link = URLComponents()
        link.scheme = SharedConstants.urlScheme
        if let id = item.browseId {
            link.host = "page"
            link.queryItems = [URLQueryItem(name: "id", value: id)]
        } else if let id = item.videoId {
            link.host = "watch"
            link.queryItems = [URLQueryItem(name: "v", value: id)]
        } else {
            return nil
        }
        return link.url
    }

    private static let coverPrefix = "widget_cover_"

    /// A small copy of a cover in the App Group, named after its address so it is fetched once.
    private static func saveCover(_ raw: String?) async -> String? {
        guard let raw, let url = URL(string: raw), let container = NowPlayingSnapshot.containerURL else { return nil }
        let digest = SHA256.hash(data: Data(raw.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        let name = coverPrefix + digest + ".jpg"
        let file = container.appending(path: name)
        if FileManager.default.fileExists(atPath: file.path) { return name }
        guard let image = await ArtworkImageCache.shared.image(for: url),
              let small = await image.byPreparingThumbnail(ofSize: CGSize(width: 180, height: 180)),
              let data = small.jpegData(compressionQuality: 0.8),
              (try? data.write(to: file, options: .atomic)) != nil else { return nil }
        return name
    }

    private static func removeUnusedCovers(keeping library: WidgetLibrary) {
        guard let container = NowPlayingSnapshot.containerURL,
              let files = try? FileManager.default.contentsOfDirectory(atPath: container.path) else { return }
        let used = Set(library.topTracks.compactMap(\.artworkFileName) + library.mixes.compactMap(\.artworkFileName))
        for name in files where name.hasPrefix(coverPrefix) && !used.contains(name) {
            try? FileManager.default.removeItem(at: container.appending(path: name))
        }
    }
}
