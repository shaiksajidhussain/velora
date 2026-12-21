import BitChordCore
import InnerTube
import SwiftUI

/// The Library's shortcut pills: Profile, History, Local Files — one sideways row of capsules.
struct LibraryChipRow: View {
    let open: (AppRoute) -> Void
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Profile", "chart.bar.xaxis", .profile, "library.profile")
                chip("History", "clock.arrow.circlepath", .history, "library.history")
                chip("Local Files", "internaldrive", .localMusic, "library.local")
            }
            .padding(.horizontal, CollectionsMetrics.gutter)
        }
        .padding(.top, 4)
        .padding(.bottom, 14)
    }

    private func chip(_ title: String, _ symbol: String, _ route: AppRoute, _ id: String) -> some View {
        Button { open(route) } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(theme.accentColor)
                Text(title).font(.inter(14, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .themedCard(in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// Songs, Playlists, Albums, Artists as a 2 × 2 grid of tiles: the name, a big count and the
/// first cover tucked into the lower-right corner.
struct LibraryTilesGrid: View {
    let page: LibraryPage?
    let open: (AppRoute) -> Void
    let showAll: (HomeShelf) -> Void

    var body: some View {
        let playlists = shelf(YTMusicRepository.playlistsShelfTitle)
        let albums = shelf("Albums")
        let artists = shelf("Artists")
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                tile("Songs", count: nil, art: nil, symbol: "music.note") { open(.localMusic) }
                tile("Playlists", count: playlists.items.count, art: playlists.items.first?.thumbnailUrl, symbol: "music.note.list") { showAll(playlists) }
            }
            HStack(spacing: 10) {
                tile("Albums", count: albums.items.count, art: albums.items.first?.thumbnailUrl, symbol: "square.stack") { showAll(albums) }
                tile("Artists", count: artists.items.count, art: artists.items.first?.thumbnailUrl, symbol: "music.mic") { showAll(artists) }
            }
        }
        .padding(.horizontal, CollectionsMetrics.gutter)
        .padding(.bottom, 18)
    }

    private func shelf(_ title: String) -> HomeShelf {
        page?.shelves.first { $0.title == title } ?? HomeShelf(title: title, items: [])
    }

    private func tile(_ title: String, count: Int?, art: String?, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                if let art {
                    ArtworkImage(art, pixels: 200, cornerRadius: 14)
                        .frame(width: 66, height: 66)
                        .rotationEffect(.degrees(8))
                        .offset(x: 12, y: 14)
                } else {
                    Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(.tertiary)
                        .padding(.trailing, 16).padding(.bottom, 14)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
                    if let count {
                        Text("\(count)").font(.inter(34, .semibold, relativeTo: .largeTitle)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .themedCard(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
