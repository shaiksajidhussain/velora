import BitChordCore
import SwiftUI

// Home sections drawn from the artists the listener plays most (the same artist pages Top Picks reads):
// their new releases, their live shows, "Similar to" panels and a "More like" row. Own layout, in the
// spirit of Mochy's Home: big rounded cards, large type, panels tinted per artist.

/// What the artist pages hold for those sections.
struct ArtistShelves: Equatable {
    struct Panel: Equatable {
        var artist: String
        var photo: String?
        var tiles: [ShelfItem]
    }

    var releases: [ShelfItem] = []
    var live: [ShelfItem] = []
    var panels: [Panel] = []
    var moreLike: (artist: String, items: [ShelfItem])?

    static func == (lhs: ArtistShelves, rhs: ArtistShelves) -> Bool {
        lhs.releases == rhs.releases && lhs.live == rhs.live && lhs.panels == rhs.panels
            && lhs.moreLike?.artist == rhs.moreLike?.artist && lhs.moreLike?.items == rhs.moreLike?.items
    }

    var isEmpty: Bool { releases.isEmpty && live.isEmpty && panels.isEmpty && moreLike == nil }

    private static func year(_ text: String) -> Int? {
        text.matches(of: #/\b(?:19|20)\d\d\b/#).last.flatMap { Int($0.output) }
    }

    private static func isRelated(_ title: String) -> Bool {
        let t = title.lowercased()
        return t.contains("fans might") || t.contains("also like") || t.contains("similar") || t.contains("related")
    }

    static func make(from pages: [ArtistPage]) -> ArtistShelves {
        var out = ArtistShelves()
        var seen = Set<String>()
        var releases: [(year: Int, item: ShelfItem)] = []
        for page in pages {
            for section in page.sections {
                let title = section.title.lowercased()
                if title.contains("live"), out.live.count < 8 {
                    for item in section.items where item.videoId != nil && seen.insert(item.videoId ?? "").inserted {
                        out.live.append(item)
                    }
                }
                if title.contains("album") || title.contains("single") {
                    for item in section.items where item.browseId?.hasPrefix("MPRE") == true && seen.insert(item.browseId ?? "").inserted {
                        if let year = year(item.subtitle) { releases.append((year, item)) }
                    }
                }
            }
        }
        out.releases = releases.sorted { $0.year > $1.year }.prefix(8).map { entry in
            var item = entry.item
            item.subtitle = String(entry.year)
            return item
        }
        out.live = Array(out.live.prefix(8))
        for page in pages {
            guard let name = page.name, !name.isEmpty else { continue }
            let related = page.sections.first(where: { isRelated($0.title) })?.items ?? []
            let own = page.sections.flatMap(\.items).filter { $0.thumbnailUrl != nil }
            let tiles = Array((related.isEmpty ? own : related).filter { $0.thumbnailUrl != nil }.prefix(8))
            guard tiles.count >= 3 else { continue }
            if out.panels.count < 2 { out.panels.append(Panel(artist: name, photo: page.thumbnailUrl, tiles: tiles)) }
            else if out.moreLike == nil { out.moreLike = (name, tiles) }
        }
        if out.moreLike == nil, let last = pages.last(where: { ($0.name ?? "").isEmpty == false }), out.panels.count == 2 {
            let items = last.sections.flatMap(\.items).filter { $0.thumbnailUrl != nil }
            if items.count >= 3 { out.moreLike = (last.name ?? "", Array(items.prefix(8))) }
        }
        return out
    }
}

struct HomeArtistSections: View {
    let shelves: ArtistShelves
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !shelves.live.isEmpty { liveShows }
            if !shelves.releases.isEmpty { newReleases }
            if !shelves.panels.isEmpty { artistList }
            if let more = shelves.moreLike { moreLike(more.artist, more.items) }
        }
    }

    private func heading(_ title: String, chevron: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(title).font(BrowseFont.headline).foregroundStyle(.primary)
            if chevron { Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.bottom, 12)
    }

    // MARK: Live shows

    private var liveShows: some View {
        let card = width * 0.84
        return VStack(alignment: .leading, spacing: 0) {
            heading("Live Shows", chevron: true)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(shelves.live.enumerated()), id: \.offset) { _, item in
                        Button { onOpen(item) } label: {
                            ZStack(alignment: .topLeading) {
                                ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.header, cornerRadius: 0)
                                    .frame(width: card, height: card * 0.78).clipped()
                                LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .center)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.inter(18, .semibold, relativeTo: .body)).lineLimit(1)
                                    Text(ShelfLocalization.cardSubtitle(item.subtitle))
                                        .font(.inter(16, .regular, relativeTo: .subheadline)).opacity(0.8).lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20).padding(.top, 18)
                            }
                            .frame(width: card, height: card * 0.78)
                            .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, 30)
    }

    // MARK: New releases

    private var newReleases: some View {
        let card = width * 0.42
        return VStack(alignment: .leading, spacing: 0) {
            heading("New from your artists")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(shelves.releases.enumerated()), id: \.offset) { _, item in
                        Button { onOpen(item) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                                    .frame(width: card, height: card).clipped()
                                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: card * 0.5, bottomLeadingRadius: 26,
                                                                      bottomTrailingRadius: 26, topTrailingRadius: card * 0.5, style: .continuous))
                                Text(item.title).font(.inter(16, .medium, relativeTo: .body)).foregroundStyle(.primary).lineLimit(1)
                                Text(item.subtitle).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                            }
                            .frame(width: card, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, 30)
    }

    // MARK: Artist list

    private var artistList: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("Artist List")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(shelves.panels.enumerated()), id: \.offset) { _, panel in panelView(panel) }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, 30)
    }

    private func tint(_ name: String) -> Color {
        let hue = Double(abs(name.unicodeScalars.reduce(7) { ($0 &* 31) &+ Int($1.value) }) % 360) / 360
        return Color(hue: hue, saturation: 0.55, brightness: 0.2)
    }

    private func panelView(_ panel: ArtistShelves.Panel) -> some View {
        let w = width * 0.86
        let tile = (w - 48 - 14) / 2.4
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ArtworkImage(panel.photo, pixels: ArtworkSize.row, cornerRadius: 27).frame(width: 54, height: 54).clipShape(Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text("Similar to").font(.inter(16, .regular, relativeTo: .subheadline)).opacity(0.75)
                    Text(panel.artist).font(.inter(32, .semibold, relativeTo: .title)).tracking(-1).lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ForEach(Array(panel.tiles.prefix(4).enumerated()), id: \.offset) { _, item in tileButton(item, size: tile, circle: false) }
                    }
                    HStack(spacing: 12) {
                        ForEach(Array(panel.tiles.dropFirst(4).prefix(4).enumerated()), id: \.offset) { _, item in tileButton(item, size: tile, circle: true) }
                    }
                }
            }
        }
        .padding(24)
        .frame(width: w, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(tint(panel.artist)))
    }

    private func tileButton(_ item: ShelfItem, size: CGFloat, circle: Bool) -> some View {
        Button { onOpen(item) } label: {
            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                .frame(width: size, height: size).clipped()
                .clipShape(RoundedRectangle(cornerRadius: circle ? size / 2 : 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
    }

    // MARK: More like

    private func moreLike(_ artist: String, _ items: [ShelfItem]) -> some View {
        let card = width * 0.42
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("More like").font(.inter(16, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Text(artist).font(.inter(28, .semibold, relativeTo: .title2)).tracking(-1).lineLimit(1)
                        Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter).padding(.bottom, 12)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        Button { onOpen(item) } label: {
                            ArtworkImage(item.thumbnailUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                                .frame(width: card, height: card).clipped()
                                .clipShape(UnevenRoundedRectangle(topLeadingRadius: card * 0.5, bottomLeadingRadius: 26,
                                                                  bottomTrailingRadius: 26, topTrailingRadius: card * 0.5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.title)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, 30)
    }
}
