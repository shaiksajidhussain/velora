import SwiftUI

// The seven Experience Packs (Phase 3.5): each sets a theme, a background, a Home, Library and player
// layout and the glass budget together, as one designed look. A pack is only a
// starting point: every part can still be changed on its own afterwards, and the pack then shows as
// "customised". Nothing here touches playback, accounts or the network.

enum ExperiencePack: String, CaseIterable, Identifiable, Sendable {
    case pureLiquid, auroraFlow, livingCinema, liquidChrome, nebulaGlass, liquidEmerald, spatialGlass

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pureLiquid: "Pure Liquid"
        case .auroraFlow: "Aurora Flow"
        case .livingCinema: "Living Cinema"
        case .liquidChrome: "Liquid Chrome"
        case .nebulaGlass: "Nebula Glass"
        case .liquidEmerald: "Liquid Emerald"
        case .spatialGlass: "Spatial Glass"
        }
    }

    var concept: String {
        switch self {
        case .pureLiquid: "Clear glass and soft reflections over cool satin."
        case .auroraFlow: "Everything floats on aurora light in violet, blue and green."
        case .livingCinema: "The artwork is the screen: posters, full-bleed art and lyrics over it."
        case .liquidChrome: "Polished steel, brushed metal and precise type."
        case .nebulaGlass: "Round glass orbs of artwork in a pink and violet nebula."
        case .liquidEmerald: "Deep jade water and tide lines."
        case .spatialGlass: "Light, layered panes set in depth."
        }
    }

    var symbol: String { home.symbol }

    var theme: ThemeID {
        switch self {
        case .pureLiquid: .pureLiquid
        case .auroraFlow: .auroraFlow
        case .livingCinema: .livingCinema
        case .liquidChrome: .liquidChrome
        case .nebulaGlass: .nebulaGlass
        case .liquidEmerald: .liquidEmerald
        case .spatialGlass: .spatialGlass
        }
    }

    var background: AppBackground {
        switch self {
        // Phase 4: still backgrounds only. The themes carry each pack's colour.
        case .pureLiquid: .silk
        case .livingCinema: .artworkAdaptive
        case .liquidChrome: .liquidMetal
        case .auroraFlow, .nebulaGlass, .liquidEmerald, .spatialGlass: .themeCanvas
        }
    }

    var home: HomeStyle {
        switch self {
        case .pureLiquid: .pureLiquid
        case .auroraFlow: .auroraFlow
        case .livingCinema: .livingCinema
        case .liquidChrome: .liquidChrome
        case .nebulaGlass: .nebulaGlass
        case .liquidEmerald: .liquidEmerald
        case .spatialGlass: .spatialGlass
        }
    }

    var player: PlayerStyle {
        switch self {
        case .pureLiquid: .pureLiquid
        case .auroraFlow: .auroraFlow
        case .livingCinema: .livingCinema
        case .liquidChrome: .liquidChrome
        case .nebulaGlass: .nebulaGlass
        case .liquidEmerald: .liquidEmerald
        case .spatialGlass: .spatialGlass
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .pureLiquid, .liquidChrome: .liquidGlass
        case .auroraFlow, .nebulaGlass: .auroraGlass
        case .livingCinema: .posterWall
        case .liquidEmerald: .mosaicFlow
        case .spatialGlass: .index
        }
    }

    var glass: GlassIntensity {
        switch self {
        case .pureLiquid, .spatialGlass, .nebulaGlass: .rich
        case .livingCinema: .reduced
        default: .standard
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
