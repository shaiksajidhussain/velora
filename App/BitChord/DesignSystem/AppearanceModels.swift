import SwiftUI

// The appearance vocabulary of the redesign: themes, Home and Now Playing layouts, Library
// layouts, visual presets and motion/glass budgets. Adapted from the VELORA design system.
// Every choice is presentation only: switching one never touches playback, the queue, accounts
// or the network.

/// The twenty-one app themes. `system` follows the Theme setting (System / Light / Dark). The last
/// seven belong to the Phase 3 experiences.
enum ThemeID: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark, oled, adaptive, midnight, amethyst, crimson, ocean, emerald, frost, sunset, obsidian, custom,
         pureLiquid, auroraFlow, livingCinema, liquidChrome, nebulaGlass, liquidEmerald, spatialGlass

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oled: "OLED Black"
        case .adaptive: "Adaptive Artwork"
        case .pureLiquid: "Pure Liquid"
        case .auroraFlow: "Aurora Flow"
        case .livingCinema: "Living Cinema"
        case .liquidChrome: "Liquid Chrome"
        case .nebulaGlass: "Nebula Glass"
        case .liquidEmerald: "Liquid Emerald"
        case .spatialGlass: "Spatial Glass"
        default: rawValue.capitalized
        }
    }
}

/// The fifteen Home layouts. Each renders the same Home feed; only the presentation differs.
enum HomeStyle: String, CaseIterable, Identifiable, Sendable {
    case modernLuxury, cinematic, nativeElegance, futureGlass, editorialBento, signature, auroraGlass, mosaicFlow,
         pureLiquid, auroraFlow, livingCinema, liquidChrome, nebulaGlass, liquidEmerald, spatialGlass

    /// VELORA Signature, drawn in the selected theme.
    static let `default` = HomeStyle.signature

    var id: String { rawValue }

    var title: String {
        switch self {
        case .modernLuxury: "Modern Luxury"
        case .cinematic: "Cinematic"
        case .nativeElegance: "Native Elegance"
        case .futureGlass: "Future Glass"
        case .editorialBento: "Editorial Bento"
        case .signature: "VELORA Signature"
        case .auroraGlass: "Aurora Glass"
        case .mosaicFlow: "Mosaic Flow"
        case .pureLiquid: "Pure Liquid"
        case .auroraFlow: "Aurora Flow"
        case .livingCinema: "Living Cinema"
        case .liquidChrome: "Liquid Chrome"
        case .nebulaGlass: "Nebula Glass"
        case .liquidEmerald: "Liquid Emerald"
        case .spatialGlass: "Spatial Glass"
        }
    }

    var summary: String {
        switch self {
        case .modernLuxury: "Black, silver hairlines and restrained type around one featured release."
        case .cinematic: "A full-bleed hero and artwork-lit sections, like opening titles."
        case .nativeElegance: "System-native, in your theme: calm cards and clear hierarchy."
        case .futureGlass: "Glowing glass frames and category tiles over deep violet light."
        case .editorialBento: "A magazine headline, a bento grid and numbered stories."
        case .signature: "VELORA's own: an arched hero and a warm glow, in your theme's colours."
        case .auroraGlass: "Aurora light behind frosted glass and a masonry of artwork."
        case .mosaicFlow: "Artwork first: an asymmetric mosaic from edge to edge."
        case .pureLiquid: "Clear glass slabs with a soft reflection across each."
        case .auroraFlow: "Rounded light over an aurora, with glowing halos."
        case .livingCinema: "A full-screen poster carousel and tall one-sheets."
        case .liquidChrome: "Polished chrome frames and steel type."
        case .nebulaGlass: "Orbs of artwork in glass rings, set in a nebula."
        case .liquidEmerald: "Artwork cut by a tide line, in deep jade glass."
        case .spatialGlass: "Floating panes in depth that tilt as you scroll."
        }
    }

    var symbol: String {
        switch self {
        case .modernLuxury: "diamond"
        case .cinematic: "film"
        case .nativeElegance: "leaf"
        case .futureGlass: "cube.transparent"
        case .editorialBento: "newspaper"
        case .signature: "sun.horizon"
        case .auroraGlass: "sparkles"
        case .mosaicFlow: "square.grid.3x3.square"
        case .pureLiquid: "drop"
        case .auroraFlow: "wind"
        case .livingCinema: "theatermasks"
        case .liquidChrome: "circle.hexagongrid"
        case .nebulaGlass: "moon.stars"
        case .liquidEmerald: "water.waves"
        case .spatialGlass: "square.3.layers.3d"
        }
    }

    /// The scheme the layout was designed in: nil follows the app theme (Signature, Native Elegance);
    /// Editorial Bento is designed for light; the rest are artwork-lit and dark. Used only when the
    /// person turns on Layout colours (`AppearanceStore.layoutColors`); otherwise every layout follows the theme.
    var designScheme: ColorScheme? {
        switch self {
        case .nativeElegance, .signature: nil
        case .editorialBento, .spatialGlass: .light
        default: .dark
        }
    }
}

/// The nineteen Now Playing layouts. All render the same player state.
enum PlayerStyle: String, CaseIterable, Identifiable, Sendable {
    case cinematic, classic, minimal, aurora, vinyl, glass, immersive, lyricsFocus, waveform, editorial, auroraGlass, mosaicFlow,
         pureLiquid, auroraFlow, livingCinema, liquidChrome, nebulaGlass, liquidEmerald, spatialGlass

    static let `default` = PlayerStyle.cinematic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .minimal: "Minimal OLED"
        case .lyricsFocus: "Lyrics Focus"
        case .auroraGlass: "Aurora Glass"
        case .mosaicFlow: "Mosaic Flow"
        case .pureLiquid: "Pure Liquid"
        case .auroraFlow: "Aurora Flow"
        case .livingCinema: "Living Cinema"
        case .liquidChrome: "Liquid Chrome"
        case .nebulaGlass: "Nebula Glass"
        case .liquidEmerald: "Liquid Emerald"
        case .spatialGlass: "Spatial Glass"
        default: rawValue.capitalized
        }
    }

    var summary: String {
        switch self {
        case .cinematic: "Full-bleed art dissolving into light."
        case .classic: "A centred cover, clear controls and nothing in the way."
        case .minimal: "True black and type. Easiest on OLED and battery."
        case .aurora: "The artwork's colours take the stage; the cover becomes a small jewel."
        case .vinyl: "A record that turns with the music and stops when you pause."
        case .glass: "A floating Liquid Glass card over the artwork."
        case .immersive: "The cover edge to edge, with live lyrics when they exist."
        case .lyricsFocus: "Synced lyrics, large and readable."
        case .waveform: "The cover over a still wash of its colours."
        case .editorial: "A magazine spread: serif type, framed art, liner-note details."
        case .auroraGlass: "A circular cover over aurora light."
        case .mosaicFlow: "Artwork edge to edge, controls on a floating glass panel."
        case .pureLiquid: "The cover in a thick glass slab, with a soft reflection."
        case .auroraFlow: "A glowing cover in aurora light."
        case .livingCinema: "Artwork fills the screen; floating controls and synced lyrics over it."
        case .liquidChrome: "A chrome-rimmed cover over brushed metal."
        case .nebulaGlass: "The cover as an orb in a glass ring, over nebula colours."
        case .liquidEmerald: "The cover cut by a tide line over jade water."
        case .spatialGlass: "A cover floating in depth, tilted toward you, on layered panes."
        }
    }

    var symbol: String {
        switch self {
        case .cinematic: "film"
        case .classic: "square.on.square"
        case .minimal: "circle.lefthalf.filled"
        case .aurora: "sparkles"
        case .vinyl: "record.circle"
        case .glass: "rectangle.on.rectangle"
        case .immersive: "rectangle.expand.vertical"
        case .lyricsFocus: "quote.bubble"
        case .waveform: "waveform"
        case .editorial: "newspaper"
        case .auroraGlass: "circle.circle"
        case .mosaicFlow: "rectangle.portrait.bottomhalf.inset.filled"
        case .pureLiquid: "drop"
        case .auroraFlow: "wind"
        case .livingCinema: "theatermasks"
        case .liquidChrome: "circle.hexagongrid"
        case .nebulaGlass: "moon.stars"
        case .liquidEmerald: "water.waves"
        case .spatialGlass: "square.3.layers.3d"
        }
    }
}

/// Library presentations, independent of the Home layout, player style and theme.
enum LibraryAppearance: String, CaseIterable, Identifiable, Sendable {
    case standard, auroraGlass, mosaicFlow, liquidGlass, posterWall, index

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Standard"
        case .auroraGlass: "Aurora Glass"
        case .mosaicFlow: "Mosaic Flow"
        case .liquidGlass: "Liquid Glass"
        case .posterWall: "Poster Wall"
        case .index: "Index"
        }
    }

    var summary: String {
        switch self {
        case .standard: "Pinned shelves and your saved items, in your theme."
        case .auroraGlass: "Frosted glass tiles over aurora light."
        case .mosaicFlow: "Artwork first, edge to edge."
        case .liquidGlass: "Glass cards with a soft reflection on each."
        case .posterWall: "Tall one-sheet posters, like a cinema lobby."
        case .index: "A dense, numbered list: titles first, small artwork."
        }
    }

    var symbol: String {
        switch self {
        case .standard: "square.stack"
        case .auroraGlass: "sparkles"
        case .mosaicFlow: "square.grid.2x2"
        case .liquidGlass: "drop"
        case .posterWall: "rectangle.portrait.on.rectangle.portrait"
        case .index: "list.number"
        }
    }

    /// Aurora, Mosaic, Liquid Glass and Poster Wall were designed dark; Standard and Index follow the theme.
    /// Applied only with Layout colours on.
    var designScheme: ColorScheme? { self == .standard || self == .index ? nil : .dark }

    /// The scheme the layout pins: its design scheme with Layout colours on, else none (the theme's).
    @MainActor var scheme: ColorScheme? { AppearanceStore.shared.layoutColors ? designScheme : nil }
}

/// How much the app moves. The system Reduce Motion setting always wins.
enum MotionIntensity: String, CaseIterable, Identifiable, Sendable {
    case off, calm, balanced, vivid

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var amount: Double {
        switch self {
        case .off: 0
        case .calm: 0.5
        case .balanced: 1
        case .vivid: 1.35
        }
    }
}

/// How much Liquid Glass the chrome uses. Reduced swaps glass for solid surfaces.
enum GlassIntensity: String, CaseIterable, Identifiable, Sendable {
    case reduced, standard, rich

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}
