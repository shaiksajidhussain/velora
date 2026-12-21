import SwiftUI

// A page that grows out of the card you tapped and shrinks back into it when you leave, on iOS 26's
// zoom transition. The card is the source (named by the page's browse id) and the page is the
// destination; a card with no page behind it names nothing and nothing zooms.

private struct ZoomSpaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    /// The namespace the tab's cards and the pages pushed over them share.
    var zoomSpace: Namespace.ID? {
        get { self[ZoomSpaceKey.self] }
        set { self[ZoomSpaceKey.self] = newValue }
    }
}

extension AppRoute {
    /// The card name a pushed page grows from: albums, playlists and artists, by browse id.
    var zoomSourceID: String? {
        switch self {
        case .album(let browseId, _), .playlist(let browseId, _), .artist(let browseId, _): "zoom.\(browseId)"
        default: nil
        }
    }
}

/// Marks a card as the place a page zooms out of.
private struct ZoomSource: ViewModifier {
    let id: String?
    @Environment(\.zoomSpace) private var space

    func body(content: Content) -> some View {
        if #available(iOS 18, *), let id, let space {
            content.matchedTransitionSource(id: "zoom.\(id)", in: space)
        } else {
            content
        }
    }
}

/// The page side: zooms from its card, or fades in blurred (the app's usual arrival) when no card is behind it.
struct ZoomArrival: ViewModifier {
    let id: String?
    let space: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18, *), let id {
            content.navigationTransition(.zoom(sourceID: id, in: space))
        } else {
            content.arrivalBlur()
        }
    }
}

extension View {
    func zoomSource(browseId: String?) -> some View { modifier(ZoomSource(id: browseId)) }
}
