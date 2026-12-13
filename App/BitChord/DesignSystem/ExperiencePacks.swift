import SwiftUI

// The Experience Packs (seven from Phase 4, seven more after Phase 5): each sets a theme, a background, the Home, Library and player
// layouts and the glass budget together, as one designed look. A pack is only a starting point:
// every part can still be changed on its own afterwards, and the pack then shows as "customised".
// No pack relies on motion: every background and layout here is still. Nothing here touches
// playback, accounts or the network. A pack saved by Phase 3 (its seven were retired) reads as none;
// the choices it had set are kept as they are.

enum ExperiencePack: String, CaseIterable, Identifiable, Sendable {
    case essential, oled, editorial, cinema, studio, liquid, soft,
         aurora, blush, lavender, coast, nordic, chrome, stage,
         monthlyPulse, soundIndex, daylight,
         dotPack, brutalPack

    var id: String { rawValue }

    /// The recommended, most battery-efficient pack.
    static let recommended = ExperiencePack.essential

    /// Packs built around one Home design and its own light; they sit beside Essential.
    static let homePacks: [ExperiencePack] = [.monthlyPulse, .soundIndex, .daylight]

    static let linePacks: [ExperiencePack] = [.dotPack, .brutalPack]
    var line: DesignLine? { Self.linePacks.firstIndex(of: self).map { DesignLine.allCases[$0] } }

    var title: String {
        switch self {
        case .dotPack, .brutalPack: line?.title ?? rawValue
        case .essential: "Essential"
        case .oled: "OLED"
        case .editorial: "Editorial"
        case .cinema: "Cinema"
        case .studio: "Studio"
        case .liquid: "Liquid"
        case .soft: "Soft"
        case .aurora: "Aurora"
        case .blush: "Blush"
        case .lavender: "Lavender"
        case .coast: "Coast"
        case .nordic: "Nordic"
        case .chrome: "Chrome"
        case .stage: "Stage"
        case .monthlyPulse: "Monthly Pulse"
        case .soundIndex: "Sound Index"
        case .daylight: "Daylight"
        }
    }

    var concept: String {
        switch self {
        case .dotPack, .brutalPack: "Home, player, mini player, Library, theme and backdrop of " + (line?.title ?? "") + "."
        case .essential: "The plainest, lightest VELORA: your system's colours, solid surfaces, dense lists. Recommended for battery."
        case .oled: "True black everywhere, for night listening and OLED screens."
        case .editorial: "Type and whitespace, like a well-set magazine."
        case .cinema: "Artwork large and edge to edge, in warm espresso tones."
        case .studio: "Precise and technical, for listening closely."
        case .liquid: "Glass surfaces on still midnight satin."
        case .soft: "Calm, light and people-first."
        case .aurora: "Northern-light colours in liquid pools, covers on a glass stage."
        case .blush: "Warm peach and rose, soft keys and gentle light."
        case .lavender: "Lilac calm with a turning record."
        case .coast: "Pale sky and sea, tall covers like posters."
        case .nordic: "Cool mint and clean lines, everything close at hand."
        case .chrome: "Polished steel and glass, covers in orbit."
        case .stage: "Deep crimson and the cover's own colours, like a concert hall."
        case .monthlyPulse: "Your month up front in a deep red light, the cover edge to edge in the player."
        case .soundIndex: "Big headlines in a warm orange light, and a player led by type."
        case .daylight: "The sky of this hour behind your music, with soft rounded controls."
        }
    }

    var symbol: String {
        switch self {
        case .dotPack, .brutalPack: line?.symbol ?? "square"
        case .essential: "leaf"
        case .oled: "circle.fill"
        case .editorial: "newspaper"
        case .cinema: "film"
        case .studio: "dial.medium"
        case .liquid: "drop"
        case .soft: "cloud"
        case .aurora: "sparkles"
        case .blush: "heart"
        case .lavender: "smoke"
        case .coast: "water.waves"
        case .nordic: "snowflake"
        case .chrome: "circle.hexagongrid"
        case .stage: "music.mic"
        case .monthlyPulse: "waveform.path.ecg"
        case .soundIndex: "textformat.size"
        case .daylight: "sun.horizon"
        }
    }

    var theme: ThemeID {
        switch self {
        case .dotPack, .brutalPack: line?.themes.first ?? .system
        case .essential: .system
        case .oled: .oled
        case .editorial: .porcelain
        case .cinema: .espresso
        case .studio: .carbon
        case .liquid: .midnightInk
        case .soft: .softSage
        case .aurora: .auroraFlow
        case .blush: .roseQuartz
        case .lavender: .amethyst
        case .coast: .ocean
        case .nordic: .nordic
        case .chrome: .titanium
        case .stage: .crimson
        case .monthlyPulse: .dark
        case .soundIndex: .terminalPaper
        case .daylight: .adaptive
        }
    }

    var background: AppBackground {
        switch self {
        case .dotPack, .brutalPack: line?.background ?? .themeCanvas
        case .essential, .editorial, .soft, .monthlyPulse, .soundIndex, .daylight: .themeCanvas
        case .oled: .pureBlack
        case .cinema, .stage: .artworkAdaptive
        case .studio, .chrome: .liquidMetal
        case .liquid: .silk
        case .aurora: .liquid
        case .blush: .softBlush
        case .lavender: .softLavender
        case .coast: .softSky
        case .nordic: .softMint
        }
    }

    var home: HomeStyle {
        switch self {
        case .dotPack, .brutalPack: line?.home ?? .default
        case .essential: .compactDaily
        case .oled: .signature
        case .editorial: .editorialStudio
        case .cinema: .coverStories
        case .studio: .modularBento
        case .liquid: .coverflow
        case .soft: .artistFirst
        case .aurora, .chrome: .coverflow
        case .blush: .signature
        case .lavender: .nativeElegance
        case .coast: .mosaicFlow
        case .nordic: .compactDaily
        case .stage: .cinematic
        case .monthlyPulse: .monthlyPulse
        case .soundIndex: .soundIndex
        case .daylight: .daylight
        }
    }

    var player: PlayerStyle {
        switch self {
        case .dotPack, .brutalPack: line?.player ?? .default
        case .essential: .classic
        case .oled: .essentialOLED
        case .editorial: .typographyFirst
        case .cinema: .fullBleed
        case .studio: .hiFiStudio
        case .liquid: .glass
        case .soft: .lyricsFirst
        case .aurora: .glass
        case .blush: .softTouch
        case .lavender: .vinyl
        case .coast, .stage: .portraitCinema
        case .nordic: .queueFocus
        case .chrome: .orbitGlass
        case .monthlyPulse: .fullBleed
        case .soundIndex: .typographyFirst
        case .daylight: .softTouch
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .dotPack, .brutalPack: line?.library ?? .standard
        case .essential, .studio: .standard
        case .oled, .editorial: .index
        case .cinema: .posterWall
        case .liquid: .liquidGlass
        case .soft, .blush: .mosaicFlow
        case .aurora, .lavender: .auroraGlass
        case .coast, .stage: .posterWall
        case .nordic: .index
        case .chrome: .liquidGlass
        case .monthlyPulse: .posterWall
        case .soundIndex: .index
        case .daylight: .mosaicFlow
        }
    }

    var glass: GlassIntensity {
        switch self {
        case .dotPack, .brutalPack: .reduced
        case .essential, .oled, .cinema, .nordic, .stage: .reduced
        case .liquid, .aurora, .chrome: .rich
        case .editorial, .studio, .soft, .blush, .lavender, .coast, .monthlyPulse, .soundIndex, .daylight: .standard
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
        if let line { store.miniPlayerStyle = line.miniPlayer }
        store.layoutColors = false
        store.experience = self
    }
}

/// The Random card beside the packs: each press puts a new look together from the built-in parts
/// (theme, background, Home, player, Library), every part different from the one showing, so a press
/// always changes something visible. System, Adaptive and Custom are left out: they follow the
/// phone, the artwork or the person's own colours rather than being a look of their own.
enum RandomLook {
    static let themes: [ThemeID] = ThemeID.builtIn.filter { ![.system, .adaptive, .custom].contains($0) }

    @MainActor static func apply(to store: AppearanceStore) {
        func pick<T: Equatable>(_ all: [T], other current: T) -> T {
            all.filter { $0 != current }.randomElement() ?? current
        }
        store.theme = pick(themes, other: store.theme)
        // My Photo only once there is one: Random shouldn't land on an empty frame.
        let backgrounds = AppBackground.allCases.filter { $0 != .myPhoto || PhotoBackground.shared.image != nil }
        store.background = pick(backgrounds, other: store.background)
        store.homeStyle = pick(HomeStyle.allCases, other: store.homeStyle)
        store.playerStyle = pick(PlayerStyle.allCases, other: store.playerStyle)
        store.libraryAppearance = pick(LibraryAppearance.allCases, other: store.libraryAppearance)
        store.layoutColors = false
        store.experience = nil
    }
}
