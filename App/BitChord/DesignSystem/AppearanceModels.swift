import SwiftUI

// The appearance vocabulary of the redesign: themes, Home and Now Playing layouts, Library
// layouts, visual presets and motion/glass budgets. Adapted from the VELORA design system.
// Every choice is presentation only: switching one never touches playback, the queue, accounts
// or the network.

/// The twenty-one app themes. `system` follows the Theme setting (System / Light / Dark). The last
/// seven belong to the Phase 3 experiences.
enum ThemeID: String, CaseIterable, Identifiable, Sendable {
    // The six every build keeps, then the five kept colour themes, then the nine Phase 4 minimal ones.
    // Aurora keeps Aurora Flow's stored value, so a saved choice reads unchanged.
    case system, light, dark, oled, adaptive, custom,
         amethyst, crimson, ocean, emerald, auroraFlow,
         porcelain, carbon, softSage, sandstone, nordic, midnightInk, roseQuartz, espresso, titanium,
         // The Terminal collection.
         terminalGreen, terminalAmber, terminalCyan, terminalPaper, terminalBeige, terminalDOS, terminalMagenta, terminalGreenBar,
         // Phase 5: the person's own theme from Custom Theme Studio (AppearanceStore.customTheme).
         dotDark, dotLight, dotCrimson, dotSmoke, brutalBanana, brutalBlue, brutalCream, brutalNight,
         studio

    var id: String { rawValue }

    /// The designed themes; the studio slot is offered by Custom Theme Studio instead.
    static var builtIn: [ThemeID] { allCases.filter { $0 != .studio } }

    var title: String {
        switch self {
        case .oled: "Pure OLED Black"
        case .adaptive: "Adaptive Artwork"
        case .custom: "Custom Accent"
        case .auroraFlow: "Aurora"
        case .softSage: "Soft Sage"
        case .midnightInk: "Midnight Ink"
        case .roseQuartz: "Rose Quartz"
        case .terminalGreen: "Phosphor Green"
        case .terminalAmber: "Amber CRT"
        case .terminalCyan: "Ice Cyan"
        case .terminalPaper: "Paper White"
        case .terminalBeige: "Beige Box"
        case .terminalDOS: "DOS Blue"
        case .terminalMagenta: "Hot Magenta"
        case .terminalGreenBar: "Green Bar"
        case .studio: "My Theme"
        case .dotDark, .dotLight, .dotCrimson, .dotSmoke, .brutalBanana, .brutalBlue, .brutalCream, .brutalNight: Self.lineThemes[self]?.title ?? rawValue
        default: rawValue.capitalized
        }
    }

    /// Reads a stored theme. Phase 4 retired ten near-duplicates; each moves to its nearest
    /// replacement, and anything unknown to System.
    init(stored raw: String?) {
        switch raw {
        case nil: self = .system
        case "midnight", "pureLiquid": self = .midnightInk
        case "obsidian": self = .carbon
        case "liquidChrome": self = .titanium
        case "frost", "spatialGlass": self = .nordic
        case "sunset": self = .crimson
        case "livingCinema": self = .espresso
        case "nebulaGlass": self = .amethyst
        case "liquidEmerald": self = .ocean
        case let raw?: self = ThemeID(rawValue: raw) ?? .system
        }
    }
}

/// The ten Home layouts (Phase 4). Each renders the same Home feed with the same actions; each has
/// its own structure: artwork sizes, hierarchy, type, section arrangement and density.
enum HomeStyle: String, CaseIterable, Identifiable, Sendable {
    // The gallery's order (stored values are the raw names, so reordering moves nothing anyone chose).
    case coverflow, matrixTerminal, amberCRT, cyberTerminal, unixMinimal, retroSystem, dosClassic,
         monthlyPulse, soundIndex, glassConsole, hello, softPress, afterglow, offset, daylight, orbit, strata,
         radioDial, polaroidWall, nativeElegance, dailyFeed, cinematic, compactDaily, ticketStubs,
         topPicks, quickPicks, shortcutGrid, moodGradient, storyRings, neonNight, dailyMixTiles, magazineCover, vinylWall, minimalMono, mosaicFlow, editorialStudio, coverStories,
         modularBento, artistFirst, galleryWall, recordCrate, cardDeck,
         timeline, mixtape, filmStrip, bookshelf,
         spotlight, chapters, typeset, glassGallery,
         dotWidgets, brutalPoster,
         signature

    /// Monthly Pulse: the Home of anyone who hasn't picked a layout.
    static let `default` = HomeStyle.monthlyPulse

    var id: String { rawValue }

    /// Reads a stored layout, moving the eleven retired ones to their successor.
    init(stored raw: String?) {
        switch raw {
        case nil: self = .default
        case "modernLuxury", "editorialBento": self = .editorialStudio
        case "livingCinema": self = .coverStories
        case "spatialGlass": self = .coverflow
        case let raw?: self = HomeStyle(rawValue: raw) ?? .default
        }
    }

    var title: String {
        switch self {
        case .dotWidgets, .brutalPoster: line?.title ?? rawValue
        case .matrixTerminal: "Matrix Terminal"
        case .amberCRT: "Amber CRT"
        case .cyberTerminal: "Cyber Terminal"
        case .unixMinimal: "Unix Minimal"
        case .retroSystem: "Retro System"
        case .dosClassic: "DOS Classic"
        case .signature: "VELORA Signature"
        case .dailyFeed: "Daily Feed"
        case .nativeElegance: "Native Elegance"
        case .cinematic: "Cinematic"
        case .mosaicFlow: "Mosaic Flow"
        case .editorialStudio: "Editorial Studio"
        case .coverStories: "Cover Stories"
        case .compactDaily: "Compact Daily"
        case .modularBento: "Modular Bento"
        case .artistFirst: "Artist First"
        case .coverflow: "Coverflow"
        case .galleryWall: "Gallery Wall"
        case .recordCrate: "Record Crate"
        case .cardDeck: "Card Deck"
        case .polaroidWall: "Polaroid Wall"
        case .radioDial: "Radio Dial"
        case .timeline: "Timeline"
        case .mixtape: "Mixtape"
        case .filmStrip: "Film Strip"
        case .bookshelf: "Bookshelf"
        case .ticketStubs: "Ticket Stubs"
        case .spotlight: "Spotlight"
        case .chapters: "Chapters"
        case .typeset: "Typeset"
        case .glassGallery: "Glass Gallery"
        case .topPicks: "Top Picks"
        case .quickPicks: "Quick Picks"
        case .shortcutGrid: "Shortcut Grid"
        case .moodGradient: "Mood Gradient"
        case .storyRings: "Story Rings"
        case .neonNight: "Neon Night"
        case .dailyMixTiles: "Daily Mix Tiles"
        case .magazineCover: "Magazine Cover"
        case .vinylWall: "Vinyl Wall"
        case .minimalMono: "Minimal Mono"
        case .monthlyPulse: "Monthly Pulse"
        case .soundIndex: "Sound Index"
        case .glassConsole: "Glass Console"
        case .hello: "Hello"
        case .softPress: "Soft Press"
        case .afterglow: "Afterglow"
        case .offset: "Offset"
        case .daylight: "Daylight"
        case .orbit: "Orbit"
        case .strata: "Strata"
        }
    }

    var summary: String {
        switch self {
        case .dotWidgets: "A dot wordmark, a mix in focus, quick tiles and recent plays."
        case .brutalPoster: "A loud poster of lopsided blocks with hard shadows."
        case .signature: "VELORA's own: arched artwork and a warm glow, in your theme's colours."
        case .nativeElegance: "System-native: calm cards and clear hierarchy."
        case .dailyFeed: "Nine tiles to a page up top, songs four to a column with Play all, wide videos and large mixes."
        case .cinematic: "A full-bleed hero and wide landscape cards, like opening titles."
        case .mosaicFlow: "Artwork first: an asymmetric mosaic from edge to edge."
        case .editorialStudio: "A dated front page: one lead story, then numbered lists under hairlines."
        case .coverStories: "One release per card, the cover filling the screen; swipe through each shelf."
        case .compactDaily: "The most on one screen: shortcuts and list rows, no hero."
        case .modularBento: "Tiles of different sizes, arranged like a bento box."
        case .artistFirst: "People before playlists: round portraits and artist-led cards."
        case .coverflow: "A swipeable cover stage with depth while you swipe, then compact shelves."
        case .galleryWall: "Covers hung like framed art: matted frames of mixed sizes, each with a placard."
        case .recordCrate: "Record sleeves with the disc half out, flipped through sideways like a crate."
        case .cardDeck: "Each shelf a deck of cards: the top card large, the rest stacked behind as you swipe."
        case .polaroidWall: "Instant photos pinned at a slight tilt, captioned by hand in the white strip."
        case .radioDial: "A tuning scale with the cover under the needle large, then numbered presets."
        case .timeline: "Your listening along a line: each shelf a stop on a thin rail, read top to bottom."
        case .mixtape: "Every release a cassette: the cover on the label, reels in the window, Side A and B."
        case .filmStrip: "Covers as frames on a strip of film, sprocket holes and frame numbers along the edge."
        case .bookshelf: "Spines standing on a shelf, one cover facing out; pull any title from the row."
        case .ticketStubs: "Each release on a ticket: the cover, Admit One and a numbered stub to tear."
        case .spotlight: "One shelf at a time on a stage: switch shelves from the tabs, swipe the covers under the light."
        case .chapters: "Home as a book: every shelf a numbered chapter, and the page settles on each as you scroll."
        case .typeset: "Words first: titles set large like a type specimen, the cover a small plate beside them."
        case .glassGallery: "Each shelf on a slab of glass over its own blurred covers, in two rows you slide through."
        case .topPicks: "Tall picture cards for your top picks, then rows of square covers with the title under each."
        case .quickPicks: "Songs four to a column you swipe through, collections in a two-row grid, a label over every heading."
        case .shortcutGrid: "Filter chips over eight shortcut tiles two to a row, then big square cards on every shelf."
        case .moodGradient: "Every shelf on a band of colour from its first cover, with large rounded cards and bold titles."
        case .storyRings: "Round covers in glowing rings along the top, then tall picture cards you swipe through."
        case .neonNight: "Near-black, covers outlined in neon glow, monospace labels and a softly pulsing dot."
        case .dailyMixTiles: "Big colour-blocked tiles, each with a large number and its cover inset at a tilt, two to a row."
        case .magazineCover: "The opening as a magazine cover with a masthead and cover lines; every shelf an article spread."
        case .vinylWall: "Record sleeves hung on a wall, the lead one large, each with its disc peeking out above."
        case .minimalMono: "Black and white only: grey covers, hairlines and large, light lowercase type."
        case .matrixTerminal: "A shell session: prompts for headings, numbered songs and a text progress bar."
        case .amberCRT: "Amber instrument panels with double lines, preset keys and a numbered programme."
        case .cyberTerminal: "A sci-fi readout: cut-corner panels, hex numbers and cyan on deep navy."
        case .unixMinimal: "Plain text only: no boxes and no artwork, just names in a quiet monospace."
        case .retroSystem: "A light 1980s desktop with windows, title bars and folders."
        case .dosClassic: "Blue file manager: double borders and every song listed as a file."
        case .monthlyPulse: "Your month first: minutes listened, your top artists ranked large, your top songs."
        case .soundIndex: "A huge headline in a warm light, then wide rows you read like a table of contents."
        case .glassConsole: "A frosted control panel: resume, a round dial of controls and two quick picks."
        case .hello: "A greeting with your name, one big card to start with, then playlists with play buttons."
        case .softPress: "Soft raised and pressed-in surfaces around a round cover you can feel."
        case .afterglow: "One pick in the glow of its own cover, and almost nothing else."
        case .offset: "Covers of different sizes set off the grid, with room to breathe."
        case .daylight: "The sky of this hour, when you usually listen, and what to play right now."
        case .orbit: "Your artists as circles, each as big as the time you give them."
        case .strata: "Every shelf a coloured sheet, laid over the one above."
        }
    }

    var symbol: String {
        switch self {
        case .dotWidgets, .brutalPoster: line?.symbol ?? "square"
        case .signature: "sun.horizon"
        case .nativeElegance: "leaf"
        case .dailyFeed: "square.grid.3x3.fill"
        case .cinematic: "film"
        case .mosaicFlow: "square.grid.3x3.square"
        case .editorialStudio: "newspaper"
        case .coverStories: "rectangle.portrait.on.rectangle.portrait"
        case .compactDaily: "list.bullet.rectangle"
        case .modularBento: "square.grid.2x2"
        case .artistFirst: "person.2.circle"
        case .coverflow: "rectangle.stack"
        case .galleryWall: "photo.artframe"
        case .recordCrate: "opticaldisc"
        case .cardDeck: "rectangle.portrait.on.rectangle.portrait.angled"
        case .polaroidWall: "photo.on.rectangle.angled"
        case .radioDial: "dial.medium"
        case .timeline: "point.topleft.down.to.point.bottomright.curvepath"
        case .mixtape: "recordingtape"
        case .filmStrip: "film.stack"
        case .bookshelf: "books.vertical"
        case .ticketStubs: "ticket"
        case .spotlight: "light.overhead.right"
        case .chapters: "book.pages"
        case .typeset: "textformat.alt"
        case .glassGallery: "square.on.square.intersection.dashed"
        case .topPicks: "rectangle.portrait.on.rectangle.portrait"
        case .quickPicks: "list.bullet.rectangle"
        case .shortcutGrid: "square.grid.2x2.fill"
        case .moodGradient: "paintpalette"
        case .storyRings: "circle.dashed.inset.filled"
        case .neonNight: "moon.stars"
        case .dailyMixTiles: "square.grid.2x2"
        case .magazineCover: "magazine"
        case .vinylWall: "record.circle"
        case .minimalMono: "circle.lefthalf.filled"
        case .matrixTerminal: "chevron.left.forwardslash.chevron.right"
        case .amberCRT: "tv"
        case .cyberTerminal: "cpu"
        case .unixMinimal: "dollarsign"
        case .retroSystem: "macwindow"
        case .dosClassic: "externaldrive"
        case .monthlyPulse: "chart.bar.xaxis"
        case .soundIndex: "textformat.size.larger"
        case .glassConsole: "dial.medium"
        case .hello: "hand.wave"
        case .softPress: "circle.circle"
        case .afterglow: "sparkle"
        case .offset: "rectangle.3.offgrid"
        case .daylight: "sun.max"
        case .orbit: "circle.hexagongrid"
        case .strata: "square.3.layers.3d"
        }
    }

    /// The scheme the layout was designed in, used only with Layout colours on (the person's explicit
    /// choice); otherwise every layout follows the theme. Cinematic and Mosaic Flow were designed dark.
    var designScheme: ColorScheme? {
        switch self {
        case .cinematic, .mosaicFlow, .neonNight: .dark
        default: nil
        }
    }
}

/// The ten Now Playing layouts (Phase 4). All render the same player state, controls and gestures.
enum PlayerStyle: String, CaseIterable, Identifiable, Sendable {
    // Phase 5 upgraded four in place under new names (Vinyl Studio, Floating Glass Dock,
    // Immersive Fullscreen, Typography OLED: the stored values are unchanged) and added three.
    case cinematic, classic, vinyl, glass, essentialOLED, fullBleed, typographyFirst, hiFiStudio, lyricsFirst, queueFocus,
         orbitGlass, portraitCinema, softTouch,
         processMonitor, scope, manPage, mediaWindow,
         dotTurntable, brutalSlab

    static let `default` = PlayerStyle.cinematic
    static let linePlayers: [PlayerStyle] = [.dotTurntable, .brutalSlab]

    var id: String { rawValue }

    /// Reads a stored layout, moving the fifteen retired ones to their successor.
    init(stored raw: String?) {
        switch raw {
        case nil: self = .default
        case "minimal": self = .essentialOLED
        case "immersive", "livingCinema", "mosaicFlow": self = .fullBleed
        case "editorial": self = .typographyFirst
        case "lyricsFocus": self = .lyricsFirst
        case "auroraGlass", "pureLiquid", "nebulaGlass", "spatialGlass": self = .glass
        case "aurora", "waveform", "auroraFlow", "liquidChrome", "liquidEmerald": self = .classic
        case let raw?: self = PlayerStyle(rawValue: raw) ?? .default
        }
    }

    var title: String {
        switch self {
        case .dotTurntable, .brutalSlab: ["Dot Turntable", "Slab Keys"][Self.linePlayers.firstIndex(of: self) ?? 0]
        case .cinematic: "Cinematic"
        case .classic: "Classic"
        case .vinyl: "Vinyl Studio"
        case .glass: "Floating Glass Dock"
        case .essentialOLED: "Essential OLED"
        case .fullBleed: "Immersive Fullscreen"
        case .typographyFirst: "Typography OLED"
        case .hiFiStudio: "Hi-Fi Studio"
        case .lyricsFirst: "Lyrics First"
        case .queueFocus: "Queue Focus"
        case .orbitGlass: "Orbit Glass"
        case .portraitCinema: "Portrait Cinema"
        case .softTouch: "Soft Touch"
        case .processMonitor: "Process Monitor"
        case .scope: "Scope"
        case .manPage: "Man Page"
        case .mediaWindow: "Media Window"
        }
    }

    var summary: String {
        switch self {
        case .dotTurntable, .brutalSlab: ["A record with a red stylus and pixel progress.", "A boxed cover, a huge title and three slab keys."][Self.linePlayers.firstIndex(of: self) ?? 0]
        case .cinematic: "Full-bleed art dissolving into light."
        case .classic: "A centred cover, clear controls and nothing in the way."
        case .vinyl: "The cover as a record's label, with grooves and a tonearm. Turning is optional."
        case .glass: "The cover fills the screen; one compact glass panel holds everything else."
        case .essentialOLED: "True black, the cover and white type. Lightest on OLED and battery."
        case .fullBleed: "The cover edge to edge behind floating controls, with contrast from the cover."
        case .typographyFirst: "Pure black, the title set large; the cover is a small credit."
        case .hiFiStudio: "Stream format and quality, large time readouts and a row of keys."
        case .lyricsFirst: "Opens on synced lyrics at full size, with compact controls."
        case .queueFocus: "The song as a header card and the queue filling the screen."
        case .orbitGlass: "A round cover in a glass ring of progress, the next and last songs either side."
        case .portraitCinema: "A tall poster of the cover, a round play key and the current lyric beneath."
        case .softTouch: "Sculpted, soft-shadowed surfaces in pastel or your theme's colours."
        case .processMonitor: "The song as a running process: meters, key commands and the queue as a list."
        case .scope: "An amber oscilloscope panel with a still pattern for each song and big keys."
        case .manPage: "The song written as a manual page: name, details, lyrics and see also."
        case .mediaWindow: "A 1980s media player window with the queue in a second window."
        }
    }

    var symbol: String {
        switch self {
        case .dotTurntable, .brutalSlab: line?.symbol ?? "square"
        case .cinematic: "film"
        case .classic: "square.on.square"
        case .vinyl: "record.circle"
        case .glass: "rectangle.on.rectangle"
        case .essentialOLED: "circle.lefthalf.filled"
        case .fullBleed: "rectangle.expand.vertical"
        case .typographyFirst: "textformat.size"
        case .hiFiStudio: "dial.medium"
        case .lyricsFirst: "quote.bubble"
        case .queueFocus: "list.number"
        case .orbitGlass: "circle.circle"
        case .portraitCinema: "rectangle.portrait"
        case .softTouch: "hand.point.up.left"
        case .processMonitor: "terminal"
        case .scope: "waveform.path"
        case .manPage: "doc.plaintext"
        case .mediaWindow: "macwindow.on.rectangle"
        }
    }
}

/// Library presentations, independent of the Home layout, player style and theme.
enum LibraryAppearance: String, CaseIterable, Identifiable, Sendable {
    case standard, auroraGlass, mosaicFlow, liquidGlass, posterWall, index, directoryTree, sortableTable, desktopFolders,
         dotIndex, cardStacks

    static let lineLibraries: [LibraryAppearance] = [.dotIndex, .cardStacks]
    var line: DesignLine? { DesignLine.allCases.first { $0.library == self } }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dotIndex, .cardStacks: ["Dot Index", "Card Stacks"][Self.lineLibraries.firstIndex(of: self) ?? 0]
        case .standard: "Standard"
        case .auroraGlass: "Aurora Glass"
        case .mosaicFlow: "Mosaic Flow"
        case .liquidGlass: "Liquid Glass"
        case .posterWall: "Poster Wall"
        case .index: "Index"
        case .directoryTree: "Directory Tree"
        case .sortableTable: "Sortable Table"
        case .desktopFolders: "Desktop Folders"
        }
    }

    var summary: String {
        switch self {
        case .dotIndex, .cardStacks: ["Numbered rows with dotted rules.", "Bright stacked cards with tilted covers."][Self.lineLibraries.firstIndex(of: self) ?? 0]
        case .standard: "Pinned shelves and your saved items, in your theme."
        case .auroraGlass: "Frosted glass tiles over aurora light."
        case .mosaicFlow: "Artwork first, edge to edge."
        case .liquidGlass: "Glass cards with a soft reflection on each."
        case .posterWall: "Tall one-sheet posters, like a cinema lobby."
        case .index: "A dense, numbered list: titles first, small artwork."
        case .directoryTree: "Your library as folders and files in a green terminal."
        case .sortableTable: "Plain rows and columns you can sort by name."
        case .desktopFolders: "Folders in a window, like an old desktop."
        }
    }

    var symbol: String {
        switch self {
        case .dotIndex, .cardStacks: line?.symbol ?? "square"
        case .standard: "square.stack"
        case .auroraGlass: "sparkles"
        case .mosaicFlow: "square.grid.2x2"
        case .liquidGlass: "drop"
        case .posterWall: "rectangle.portrait.on.rectangle.portrait"
        case .index: "list.number"
        case .directoryTree: "list.bullet.indent"
        case .sortableTable: "tablecells"
        case .desktopFolders: "folder"
        }
    }

    /// Aurora, Mosaic, Liquid Glass and Poster Wall were designed dark; Standard and Index follow the theme.
    /// Applied only with Layout colours on.
    var designScheme: ColorScheme? { self == .standard || self == .index || terminalLook != nil || line != nil ? nil : .dark }

    /// The scheme the layout pins: its design scheme with Layout colours on, else none (the theme's).
    /// A terminal layout always draws on its own screen.
    @MainActor var scheme: ColorScheme? {
        if let terminalLook { return TerminalKit.paired(terminalLook).scheme }
        return AppearanceStore.shared.layoutColors ? designScheme : nil
    }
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
