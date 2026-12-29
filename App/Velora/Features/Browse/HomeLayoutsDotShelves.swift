import VeloraCore
import SwiftUI

// Dot Matrix shelves: not every shelf as the same numbered list. A song shelf stays the numbered list
// (LineShelfRow's own); each other kind of shelf takes a form of its own, all in the layout's thin
// outlines and dotted heading.

enum DotShelfForm {
    /// Songs: the numbered rows.
    case list
    /// Albums, singles and releases: square covers in a row, the title and artist under each.
    case covers
    /// Mixes, playlists, recaps: tall covers in a row.
    case grid
    /// Artists: round covers.
    case circles
    /// Everything else: wide cards with the title on the cover.
    case wide

    static func of(_ shelf: HomeShelf) -> DotShelfForm {
        if shelf.isMostlySongs { return .list }
        let title = shelf.title.lowercased()
        if ["album", "single", "release"].contains(where: title.contains) { return .covers }
        if ["mix", "playlist", "recap", "community", "hitlist", "discover", "radio", "station"].contains(where: title.contains) { return .grid }
        if ["artist", "similar", "fans", "following"].contains(where: title.contains) { return .circles }
        return .wide
    }
}

struct DotShelfRow: View {
    let shelf: HomeShelf
    let form: DotShelfForm
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    private var inner: CGFloat { max(width - BrowseMetrics.gutter * 2, 200) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LineShelfHeader(line: .dot, shelf: shelf)
            switch form {
            case .covers: sideways(width: 148, height: 148, corner: 16)
            case .circles: sideways(width: 112, height: 112, corner: 56, centered: true)
            case .wide: sideways(width: min(inner * 0.78, 300), height: 150, corner: 18, overlay: true)
            case .grid: sideways(width: 138, height: 190, corner: 22)
            case .list: EmptyView()
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
    }

    private func sideways(width cardWidth: CGFloat, height: CGFloat, corner: CGFloat, centered: Bool = false, overlay: Bool = false) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(Array(shelf.items.prefix(20).enumerated()), id: \.offset) { _, item in
                    card(item, width: cardWidth, height: height, corner: corner, centered: centered, overlay: overlay)
                }
            }
        }
        .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
    }

    private func card(_ item: ShelfItem, width: CGFloat, height: CGFloat, corner: CGFloat, centered: Bool, overlay: Bool, sideways: Bool = false) -> some View {
        VStack(alignment: centered ? .center : .leading, spacing: 5) {
            LineCover(line: .dot, url: item.thumbnailUrl, corner: corner)
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.primary.opacity(0.18), lineWidth: 1))
                .overlay(alignment: .bottomLeading) {
                    if overlay {
                        Text(item.title)
                            .font(.inter(16, .semibold, relativeTo: .body))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                    }
                }
            if !overlay {
                Text(item.title).font(.inter(13, .medium, relativeTo: .footnote)).lineLimit(1)
                if !item.subtitle.isEmpty {
                    Text(ShelfLocalization.cardSubtitle(item.subtitle)).font(.inter(12, .regular, relativeTo: .caption))
                        .foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .multilineTextAlignment(centered ? .center : .leading)
        .frame(width: width)
        .contentShape(Rectangle())
        .cardGestures(item: item, sideways: sideways, onOpen: onOpen, onMenu: onMenu)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("shelfCard")
    }
}
