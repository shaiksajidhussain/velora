import SwiftUI

// The eight Experience Packs (Phase 3.5): each sets a theme, a background, a Home, Library and player
// layout, a visual preset and the glass budget together, as one designed look. A pack is only a
// starting point: every part can still be changed on its own afterwards, and the pack then shows as
// "customised". Nothing here touches playback, accounts or the network.

enum ExperiencePack: String, CaseIterable, Identifiable, Sendable {
    case pureLiquid, auroraFlow, livingCinema, liquidChrome, nebulaGlass, liquidEmerald, spatialGlass, crimsonEclipse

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
        case .crimsonEclipse: "Crimson Eclipse"
        }
    }

    var concept: String {
        switch self {
        case .pureLiquid: "Clear glass and gliding reflections over a cool, still dark."
        case .auroraFlow: "Everything floats on a living aurora that never stops moving."
        case .livingCinema: "The artwork is the screen: posters, full-bleed art and lyrics over it."
        case .liquidChrome: "Polished steel, flowing liquid metal and precise type."
        case .nebulaGlass: "Orbs of artwork drifting in a pink and violet nebula."
        case .liquidEmerald: "Deep jade water, tide lines and caustic light."
        case .spatialGlass: "Light, layered panes floating in depth, tilting toward you."
        case .crimsonEclipse: "Black, sharp and lit only by a red corona."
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
        case .crimsonEclipse: .crimsonEclipse
        }
    }

    var background: AppBackground {
        switch self {
        case .pureLiquid: .silkMotion
        case .auroraFlow: .livingAurora
        case .livingCinema: .artworkFusion
        case .liquidChrome: .liquidMetal
        case .nebulaGlass: .cosmicDrift
        case .liquidEmerald: .oceanFlow
        case .spatialGlass: .dreamFlow
        case .crimsonEclipse: .liquidLava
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
        case .crimsonEclipse: .crimsonEclipse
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
        case .crimsonEclipse: .crimsonEclipse
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .pureLiquid, .liquidChrome: .liquidGlass
        case .auroraFlow, .nebulaGlass: .auroraGlass
        case .livingCinema, .crimsonEclipse: .posterWall
        case .liquidEmerald: .mosaicFlow
        case .spatialGlass: .index
        }
    }

    var preset: VisualPreset {
        switch self {
        case .pureLiquid: .liquidReflection
        case .auroraFlow: .auroraRibbons
        case .livingCinema: .cinematicDepth
        case .liquidChrome: .chromeFlow
        case .nebulaGlass: .nebulaSwirl
        case .liquidEmerald: .emeraldTide
        case .spatialGlass: .spatialLayers
        case .crimsonEclipse: .eclipseCorona
        }
    }

    var glass: GlassIntensity {
        switch self {
        case .pureLiquid, .spatialGlass, .nebulaGlass: .rich
        case .crimsonEclipse, .livingCinema: .reduced
        default: .standard
        }
    }

    /// Whether the store's choices are this pack's, part for part.
    @MainActor func matches(_ store: AppearanceStore) -> Bool {
        store.theme == theme && store.background == background && store.homeStyle == home && store.playerStyle == player
            && store.libraryAppearance == library && store.visualPreset == preset && store.glassIntensity == glass
    }

    /// Sets every part of the pack. Layout colours go off so the layouts draw in the pack's theme.
    @MainActor func apply(to store: AppearanceStore) {
        store.theme = theme
        store.background = background
        store.homeStyle = home
        store.playerStyle = player
        store.libraryAppearance = library
        store.visualPreset = preset
        store.glassIntensity = glass
        store.layoutColors = false
        store.experience = self
    }
}
