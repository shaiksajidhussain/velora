import SwiftUI

// The seven Experience Packs (Phase 4): each sets a theme, a background, the Home, Library and player
// layouts and the glass budget together, as one designed look. A pack is only a starting point:
// every part can still be changed on its own afterwards, and the pack then shows as "customised".
// No pack relies on motion: every background and layout here is still. Nothing here touches
// playback, accounts or the network. A pack saved by Phase 3 (its seven were retired) reads as none;
// the choices it had set are kept as they are.

enum ExperiencePack: String, CaseIterable, Identifiable, Sendable {
    case essential, oled, editorial, cinema, studio, liquid, soft

    var id: String { rawValue }

    /// The recommended, most battery-efficient pack.
    static let recommended = ExperiencePack.essential

    var title: String {
        switch self {
        case .essential: "Essential"
        case .oled: "OLED"
        case .editorial: "Editorial"
        case .cinema: "Cinema"
        case .studio: "Studio"
        case .liquid: "Liquid"
        case .soft: "Soft"
        }
    }

    var concept: String {
        switch self {
        case .essential: "The plainest, lightest VELORA: your system's colours, solid surfaces, dense lists. Recommended for battery."
        case .oled: "True black everywhere, for night listening and OLED screens."
        case .editorial: "Type and whitespace, like a well-set magazine."
        case .cinema: "Artwork large and edge to edge, in warm espresso tones."
        case .studio: "Precise and technical, for listening closely."
        case .liquid: "Glass surfaces on still midnight satin."
        case .soft: "Calm, light and people-first."
        }
    }

    var symbol: String {
        switch self {
        case .essential: "leaf"
        case .oled: "circle.fill"
        case .editorial: "newspaper"
        case .cinema: "film"
        case .studio: "dial.medium"
        case .liquid: "drop"
        case .soft: "cloud"
        }
    }

    var theme: ThemeID {
        switch self {
        case .essential: .system
        case .oled: .oled
        case .editorial: .porcelain
        case .cinema: .espresso
        case .studio: .carbon
        case .liquid: .midnightInk
        case .soft: .softSage
        }
    }

    var background: AppBackground {
        switch self {
        case .essential, .editorial, .soft: .themeCanvas
        case .oled: .pureBlack
        case .cinema: .artworkAdaptive
        case .studio: .liquidMetal
        case .liquid: .silk
        }
    }

    var home: HomeStyle {
        switch self {
        case .essential: .compactDaily
        case .oled: .signature
        case .editorial: .editorialStudio
        case .cinema: .coverStories
        case .studio: .modularBento
        case .liquid: .coverflow
        case .soft: .artistFirst
        }
    }

    var player: PlayerStyle {
        switch self {
        case .essential: .classic
        case .oled: .essentialOLED
        case .editorial: .typographyFirst
        case .cinema: .fullBleed
        case .studio: .hiFiStudio
        case .liquid: .glass
        case .soft: .lyricsFirst
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .essential, .studio: .standard
        case .oled, .editorial: .index
        case .cinema: .posterWall
        case .liquid: .liquidGlass
        case .soft: .mosaicFlow
        }
    }

    var glass: GlassIntensity {
        switch self {
        case .essential, .oled, .cinema: .reduced
        case .liquid: .rich
        case .editorial, .studio, .soft: .standard
        }
    }

    /// Whether the store's choices are this pack's, part for part.
    @MainActor func matches(_ store: AppearanceStore) -> Bool {
        store.theme == theme && store.background == background && store.homeStyle == home && store.playerStyle == player
            && store.libraryAppearance == library && store.glassIntensity == glass
    }

    /// Sets every part of the pack. Layout colours go off so the layouts draw in the pack's theme.
    @MainActor func apply(to store: AppearanceStore) {
        store.theme = theme
        store.background = background
        store.homeStyle = home
        store.playerStyle = player
        store.libraryAppearance = library
        store.glassIntensity = glass
        store.layoutColors = false
        store.experience = self
    }
}
