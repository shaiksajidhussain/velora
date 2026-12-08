import BitChordCore
import InnerTube
import SwiftUI

// The listener's own station, signed in: songs they have already played or liked, shuffled. It is one
// more card in a row of the feed, so every Home layout draws it the way it draws the rest.

enum StationTile {
    /// Not a real address: ArtworkImage draws the card's art for it instead of loading anything.
    static let artwork = "velora://station"
    /// A station's length.
    static let stationSize = 60

    /// "Asha's Station", or "Your Station" when the account has no name.
    static func title(_ name: String?) -> String {
        let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Your Station" : "\(name)'s Station"
    }

    static func item(name: String?) -> ShelfItem {
        ShelfItem(title: title(name), subtitle: "Songs you've played and liked", thumbnailUrl: artwork,
                  videoId: nil, browseId: artwork)
    }

    static func isStation(_ item: ShelfItem) -> Bool { item.browseId == artwork }

    /// The feed with the station leading its made-for-you row; without one, Recents, then the first
    /// row with anything in it.
    static func adding(to shelves: [HomeShelf], name: String?) -> [HomeShelf] {
        func titled(_ words: [String]) -> Int? {
            shelves.firstIndex { shelf in words.contains { shelf.title.lowercased().contains($0) } }
        }
        guard let index = titled(["top picks", "made for you"])
            ?? shelves.firstIndex(where: HomeLeadOrder.isDailyMixes)
            ?? titled([HomeScreen.recentsTitle.lowercased()])
            ?? shelves.firstIndex(where: { !$0.items.isEmpty }) else { return shelves }
        var page = shelves
        page[index].items.insert(item(name: name), at: 0)
        return page
    }

    /// Played and liked songs only, each once, in a new order every time.
    static func songs(history: [Song], liked: [Song]) -> [Song] {
        var seen = Set<String>()
        let old = (history + liked).filter { seen.insert($0.videoId).inserted }
        return Array(old.shuffled().prefix(stationSize))
    }
}

/// The station card's artwork: rings around a radio mark, in the listener's accent colour.
struct StationTileArt: View {
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Color.black
                LinearGradient(colors: [theme.accentColor, theme.accentColor.opacity(0.45)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                ForEach(1..<4) { ring in
                    Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1)
                        .frame(width: side * (0.34 + 0.24 * CGFloat(ring)))
                }
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: max(side * 0.28, 12), weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}
