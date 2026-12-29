import VeloraCore
import InnerTube
import SwiftUI

/// What the Library is narrowed to: everything, or one shelf.
enum LibraryFilter: String, CaseIterable, Identifiable {
    case all, playlists, albums, artists, onDevice
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "All"
        case .playlists: "Playlists"
        case .albums: "Albums"
        case .artists: "Artists"
        case .onDevice: L10n.onDevice
        }
    }
}

/// The Library's search field: filters the shelves below it as you type.
struct LibrarySearchField: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search your library", text: $text)
                .focused($focused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityIdentifier("library.search")
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
            }
        }
        .font(.inter(16, .regular, relativeTo: .body))
        .padding(.horizontal, 14)
        .frame(height: 46)
        .themedCard(in: Capsule())
        .padding(.horizontal, CollectionsMetrics.gutter)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }
}

/// The Library's filter chips, then the shortcuts (History, Profile) that open their own pages.
struct LibraryChipRow: View {
    @Binding var filter: LibraryFilter
    let open: (AppRoute) -> Void
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases) { item in
                    let on = item == filter
                    Button {
                        withAnimation(Motion.fade) { filter = item }
                    } label: {
                        Text(item.title)
                            .font(.inter(14, on ? .semibold : .medium, relativeTo: .subheadline))
                            .foregroundStyle(on ? Color.black : Color.primary)
                            .padding(.horizontal, 14).frame(height: 38)
                            .background(on ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(Color.white.opacity(0.08)), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                shortcut("History", "clock.arrow.circlepath", .history, "library.history")
                shortcut("Profile", "chart.bar.xaxis", .profile, "library.profile")
            }
            .padding(.horizontal, CollectionsMetrics.gutter)
        }
        .padding(.bottom, 14)
    }

    private func shortcut(_ title: String, _ symbol: String, _ route: AppRoute, _ id: String) -> some View {
        Button { open(route) } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).foregroundStyle(theme.accentColor)
                Text(title).font(.inter(14, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
            }
            .padding(.horizontal, 14).frame(height: 38)
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14)))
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

    /// A tile in the look of the Replay card above: the cover's colours as the face (a gradient of its own where there is no cover),
    /// a small widely spaced caps line, the count in polished type, and the tilted cover or Motion Object in the corner.
    private func tile(_ title: String, count: Int?, art: String?, symbol: String, action: @escaping () -> Void) -> some View {
        let tint = Self.tint(title)
        return Button(action: action) {
            ZStack(alignment: .topLeading) {
                if art != nil {
                    ReplayMeshBackground(artwork: art, blurRadius: 30)
                } else {
                    LinearGradient(colors: [tint.opacity(0.85), tint.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                LinearGradient(stops: [.init(color: .black.opacity(0.12), location: 0), .init(color: .black.opacity(0.5), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title.uppercased())
                        .font(.inter(11, .semibold, relativeTo: .caption)).tracking(1.4)
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer(minLength: 0)
                    if let count {
                        Text("\(count)")
                            .font(.inter(30, .bold, relativeTo: .title))
                            .foregroundStyle(ReplayInk.polished)
                            .shadow(color: .black.opacity(0.6), radius: 2, y: 1.2)
                    } else {
                        Text("ON DEVICE")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced)).tracking(1.6)
                            .foregroundStyle(ReplayInk.polished)
                            .shadow(color: .black.opacity(0.6), radius: 2, y: 1.2)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                corner(art: art, title: title, symbol: symbol)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            .frame(maxWidth: .infinity, minHeight: 112)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            .environment(\.colorScheme, .dark)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func corner(art: String?, title: String, symbol: String) -> some View {
        if let art {
            ArtworkImage(art, pixels: 200, cornerRadius: 12)
                .frame(width: 58, height: 58)
                .rotationEffect(.degrees(8))
                .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
                .padding(.trailing, 10).padding(.bottom, 10)
        } else if AppearanceStore.shared.motionObjects {
            MotionObjectSlot(seed: title, spot: .tile, size: 48).padding(.trailing, 12).padding(.bottom, 10)
        } else {
            Image(systemName: symbol).font(.system(size: 30, weight: .light)).foregroundStyle(.white.opacity(0.6))
                .padding(.trailing, 12).padding(.bottom, 10)
        }
    }

    /// Each tile's own colour when it has no cover to take one from.
    private static func tint(_ title: String) -> Color {
        switch title {
        case "Songs": Color(red: 0.55, green: 0.25, blue: 0.75)
        case "Playlists": Color(red: 0.85, green: 0.35, blue: 0.35)
        case "Albums": Color(red: 0.2, green: 0.5, blue: 0.75)
        default: Color(red: 0.8, green: 0.5, blue: 0.2)
        }
    }
}
