import BitChordCore
import SwiftUI

/// One Home Studio section, drawn in the style the listener chose. Each style is one of the Home
/// layouts' own forms, so a custom Home looks like it belongs with the 26.
struct HomeStudioSection: View {
    let entry: HomeStudioEntry
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        switch entry.style {
        case .cinematicHero:
            StyledHomeHero(style: .cinematic, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case .mosaic:
            StyledHomeHero(style: .mosaicFlow, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case .bento:
            StyledHomeHero(style: .modularBento, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case .portraits:
            StyledShelfRow(style: .artistFirst, shelf: shelf, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
        case .compactGrid:
            StyledShelfRow(style: .quickPicks, shelf: shelf, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
        case .carousel:
            HomeShelfRow(shelf: shelf, onOpen: onOpen, onMenu: onMenu)
        }
    }
}
