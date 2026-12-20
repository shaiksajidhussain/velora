import BitChordCore
import SwiftUI

/// One Home Studio section, drawn in the style the listener chose. Each style is one of the Home
/// layouts' own forms, so a custom Home looks like it belongs with the layouts.
struct HomeStudioSection: View {
    let entry: HomeStudioEntry
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        switch entry.style.raw {
        case "cinematicHero":
            StyledHomeHero(style: .editorialStudio, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case "mosaic":
            StyledHomeHero(style: .modularBento, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case "bento":
            StyledHomeHero(style: .modularBento, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        case "portraits":
            StyledShelfRow(style: .artistFirst, shelf: shelf, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
        case "compactGrid":
            StyledShelfRow(style: .compactDaily, shelf: shelf, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
        default:
            if let layout = entry.style.layout {
                // Any Home layout: its big opening or its plain shelf rows, as the listener chose.
                if entry.showsOpening {
                    StyledHomeHero(style: layout, shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
                } else {
                    StyledShelfRow(style: layout, shelf: shelf, index: 1, width: width, onOpen: onOpen, onMenu: onMenu)
                }
            } else {
                HomeShelfRow(shelf: shelf, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}
