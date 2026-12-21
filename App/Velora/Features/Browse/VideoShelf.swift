import VeloraCore
import SwiftUI

// Music videos, as the Android app lays them out (VideoShelfCard): each still at its own 16:9
// rather than cropped into a square.

extension ShelfItem {
    /// A music video's card: it plays, and its picture is a YouTube still rather than a cover.
    var isVideoCard: Bool {
        videoId?.isEmpty == false && thumbnailUrl?.contains("i.ytimg.com") == true
    }
}

extension HomeShelf {
    /// More videos than anything else.
    var isVideoShelf: Bool {
        items.count(where: \.isVideoCard) * 2 > items.count
    }
}

/// The cards of a video shelf, under whatever heading the caller draws.
struct VideoCardsRow: View {
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VideoShelfCard(item: item)
                        .cardGestures(item: item, sideways: false, onOpen: onOpen, onMenu: onMenu)
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .scrollClipDisabled()
    }
}

private struct VideoShelfCard: View {
    let item: ShelfItem
    private let width: CGFloat = 248

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(width: width, height: width * 9 / 16)
                .overlay { ArtworkImage(item.thumbnailUrl, pixels: 720, cornerRadius: 0) }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(.black.opacity(0.45), in: Circle())
                }
            Text(item.title)
                .font(BrowseFont.title)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .padding(.top, 10)
            Text(item.subtitle)
                .font(.inter(15, .regular, relativeTo: .subheadline))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
