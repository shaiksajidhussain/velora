import XCTest

/// A scripted walk through VELORA's looks, paced for a screen recording: a song plays, the player
/// opens, then Experience Packs, backgrounds and the Home and player layouts change one after
/// another. Not a check: it runs only with VELORA_DEMO_REEL=1 in the test runner's environment
/// (TEST_RUNNER_VELORA_DEMO_REEL=1 for xcodebuild), and keeps a screenshot at each beat.
final class DemoReelUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["VELORA_DEMO_REEL"] == "1", "demo reel only on request")
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitesting",
            "-appearance.theme", "carbon", "-appearance.background", "artworkSilk", "-appearance.homeStyle", "cinematic",
            "-appearance.playerStyle", "cinematic", "-last_player_screen", "MAIN"]
        app.launch()
    }

    func testDemoReel() {
        let query = ProcessInfo.processInfo.environment["VELORA_DEMO_SONG"] ?? "Blinding Lights The Weeknd"
        hold(4)
        snap("01-home")

        // A song, so the artwork backgrounds have colours to take.
        let searchTab = app.tabBars.buttons.element(boundBy: 3)
        guard searchTab.waitForExistence(timeout: 15) else { return }
        searchTab.tap()
        let field = app.textFields["search.field"]
        guard field.waitForExistence(timeout: 10) else { return }
        field.tap()
        field.typeText(query + "\n")
        let song = element("songRow")
        guard song.waitForExistence(timeout: 30) else { return }
        hold(1.5)
        snap("02-search")
        song.tap()
        guard app.staticTexts["miniPlayer.title"].waitForExistence(timeout: 20) else { return }
        hold(2)

        // The player, in the look it launched with.
        element("miniPlayer").tap()
        hold(4)
        snap("03-player")
        closePlayer()

        // Home, then the Appearance sheet.
        app.tabBars.buttons.element(boundBy: 0).tap()
        hold(2.5)
        snap("04-home-playing")
        let palette = app.buttons["home.appearance"]
        guard palette.waitForExistence(timeout: 10) else { return }
        palette.tap()
        hold(2)
        snap("05-appearance")

        // Experience Packs: each one restyles the whole app at once.
        for (i, pack) in ["oled", "cinema", "liquid", "aurora", "blush", "nordic", "stage"].enumerated() {
            let card = element("pack.\(pack)")
            var drags = 0
            while !onScreen(card) && drags < 12 {
                // Drag the strip about one card at a time towards the card (off to the right unless
                // it has already been passed).
                let leftOfScreen = card.exists && card.frame.maxX < 0
                let from = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: leftOfScreen ? 70 : 330, dy: 240))
                from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: leftOfScreen ? 150 : -150, dy: 0)))
                hold(0.4)
                drags += 1
            }
            guard onScreen(card) else { continue }
            tapCentre(card)
            hold(1.8)
            if i % 2 == 0 { snap("06-pack-\(pack)") }
        }

        // Backgrounds that follow the song.
        openTile("background")
        for bg in ["artworkSilk", "artworkLiquid", "artworkAdaptive", "silk", "liquidMetal", "artworkSilk"] {
            tapScrolling("background.\(bg)")
            hold(1.6)
        }
        snap("07-backgrounds")
        back()

        // Home layouts.
        openTile("home")
        for style in ["coverflow", "polaroidWall", "radioDial", "cinematic"] {
            tapScrolling("homeLayout.\(style)")
            hold(1.6)
        }
        snap("08-home-layouts")
        back()

        // Player layouts.
        openTile("player")
        for style in ["vinyl", "glass", "fullBleed", "typographyFirst", "cinematic"] {
            tapScrolling("playerLayout.\(style)")
            hold(1.6)
        }
        snap("09-player-layouts")
        back()

        // Themes.
        openTile("themes")
        for theme in ["midnightInk", "amethyst", "roseQuartz", "ocean", "carbon"] {
            tapScrolling("theme.\(theme)")
            hold(1.4)
        }
        snap("10-themes")
        back()
        hold(1)

        // Out of the sheet: the result, on Home and in the player.
        app.navigationBars.buttons["Done"].firstMatch.tap()
        hold(3)
        snap("11-home-final")
        element("miniPlayer").tap()
        hold(4)
        snap("12-player-final")
        closePlayer()
        hold(2)
    }

    /// Opens the sheet and keeps what XCTest sees of it, to find the tiles' identifiers.
    func testDumpAppearanceSheet() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["VELORA_DEMO_DUMP"] == "1")
        let palette = app.buttons["home.appearance"]
        XCTAssertTrue(palette.waitForExistence(timeout: 15))
        palette.tap()
        hold(2)
        tapCentre(element("pack.oled"))
        hold(1.5)
        openTile("background")
        let dump = XCTAttachment(string: app.debugDescription)
        dump.name = "sheet-hierarchy"
        dump.lifetime = .keepAlways
        add(dump)
    }

    /// The longer reel: every change is shown where it lands. Open Appearance, change one thing,
    /// Done, then Home and Now Playing in the new look. Prints `REELMARK show|end <epoch>` around
    /// each showing so the edit keeps those at full speed and hurries the navigation between.
    func testDemoReelTour() {
        let query = ProcessInfo.processInfo.environment["VELORA_DEMO_SONG"] ?? "Blinding Lights The Weeknd"
        hold(3)
        let searchTab = app.tabBars.buttons.element(boundBy: 3)
        guard searchTab.waitForExistence(timeout: 15) else { return }
        searchTab.tap()
        let field = app.textFields["search.field"]
        guard field.waitForExistence(timeout: 10) else { return }
        field.tap()
        field.typeText(query + "\n")
        let song = element("songRow")
        guard song.waitForExistence(timeout: 30) else { return }
        song.tap()
        guard app.staticTexts["miniPlayer.title"].waitForExistence(timeout: 20) else { return }
        homeTab()
        hold(2)

        // The look it starts in.
        showHome("00-start", scroll: true)
        showPlayer("00-start")

        // Experience Packs: the whole app, one tap each.
        for pack in ["cinema", "aurora", "blush", "stage"] {
            guard openSheet() else { continue }
            applyPack(pack)
            closeSheet()
            showHome("pack-\(pack)", scroll: false)
            showPlayer("pack-\(pack)")
        }

        // Backgrounds that take the song's colours.
        for bg in ["artworkSilk", "artworkLiquid"] {
            guard openSheet() else { continue }
            openTile("background"); tapScrolling("background.\(bg)"); hold(1); back()
            closeSheet()
            showHome("bg-\(bg)", scroll: false)
            showPlayer("bg-\(bg)")
        }

        // Home layouts.
        for style in ["coverflow", "polaroidWall", "radioDial"] {
            guard openSheet() else { continue }
            openTile("home"); tapScrolling("homeLayout.\(style)"); hold(1); back()
            closeSheet()
            showHome("home-\(style)", scroll: true)
        }

        // Player layouts.
        for style in ["vinyl", "glass", "fullBleed"] {
            guard openSheet() else { continue }
            openTile("player"); tapScrolling("playerLayout.\(style)"); hold(1); back()
            closeSheet()
            showPlayer("player-\(style)")
        }

        // Themes: a light one, then a dark one to finish.
        for theme in ["porcelain", "midnightInk"] {
            guard openSheet() else { continue }
            openTile("themes"); tapScrolling("theme.\(theme)"); hold(1); back()
            closeSheet()
            showHome("theme-\(theme)", scroll: false)
            showPlayer("theme-\(theme)")
        }
        hold(1)
    }

    /// The layouts reel: Home layouts, then player layouts, then themes, then the music itself
    /// (player, lyrics, queue). Animated artwork is off so every player layout shows its own shape.
    /// Marks `pick`/`pickend` around each chosen tile and `show`/`end` around each showing.
    func testDemoReelLayouts() {
        app.terminate()
        app.launchArguments += ["-animated_canvas", "NO"]
        app.launch()
        let query = ProcessInfo.processInfo.environment["VELORA_DEMO_SONG"] ?? "Blinding Lights The Weeknd"
        hold(3)
        let searchTab = app.tabBars.buttons.element(boundBy: 3)
        guard searchTab.waitForExistence(timeout: 15) else { return }
        searchTab.tap()
        let field = app.textFields["search.field"]
        guard field.waitForExistence(timeout: 10) else { return }
        field.tap()
        field.typeText(query + "\n")
        let song = element("songRow")
        guard song.waitForExistence(timeout: 30) else { return }
        song.tap()
        guard app.staticTexts["miniPlayer.title"].waitForExistence(timeout: 20) else { return }
        homeTab()
        hold(2)
        showHome("start", scroll: false)

        for style in ["coverflow", "polaroidWall", "radioDial", "nativeElegance", "cinematic"] {
            choose(tile: "home", item: "homeLayout.\(style)")
            showHome("home-\(style)", scroll: false)
        }
        for style in ["vinyl", "glass", "fullBleed", "classic", "typographyFirst", "cinematic"] {
            choose(tile: "player", item: "playerLayout.\(style)")
            showPlayer("player-\(style)")
        }
        for theme in ["porcelain", "amethyst", "ocean", "roseQuartz", "midnightInk"] {
            choose(tile: "themes", item: "theme.\(theme)")
            showHome("theme-\(theme)", scroll: false)
            showPlayer("theme-\(theme)")
        }

        // The music: the player, its lyrics, its queue.
        let mini = element("miniPlayer")
        guard mini.waitForExistence(timeout: 5) else { return }
        mini.tap()
        hold(1)
        mark("show"); hold(3); mark("end")
        let lyrics = app.buttons["nowPlaying.lyrics"]
        if lyrics.waitForExistence(timeout: 5) {
            lyrics.tap(); hold(1)
            mark("show"); hold(6); mark("end")
            snap("music-lyrics")
            lyrics.tap(); hold(1)
        }
        let queue = app.buttons["nowPlaying.queue"]
        if queue.waitForExistence(timeout: 5) {
            queue.tap(); hold(1)
            mark("show"); hold(4); mark("end")
            snap("music-queue")
            queue.tap(); hold(1)
        }
        mark("show"); hold(3); mark("end")
        closePlayer()
    }

    /// Every layout for certain: the app is relaunched with each one set (launch arguments), so no
    /// tap can miss. Galleries first, then each Home layout on Home, each player layout in the
    /// player, then themes, then lyrics. Marks `show`/`end` around everything worth keeping.
    func testDemoReelRelaunch() {
        let base = ["-appearance.theme", "carbon", "-appearance.background", "artworkSilk", "-animated_canvas", "NO", "-last_player_screen", "MAIN"]
        let song = ProcessInfo.processInfo.environment["VELORA_DEMO_SONG"] ?? "As It Was Harry Styles"

        func relaunch(_ look: [String]) {
            app.terminate()
            app.launchArguments = ["-uitesting"] + base + look
            app.launch()
            hold(2.5)
            play(song)
            homeTab()
            hold(1.5)
        }

        // The galleries: every layout's live preview at once.
        relaunch(["-appearance.homeStyle", "cinematic", "-appearance.playerStyle", "cinematic"])
        if openSheet() {
            openTile("home"); mark("show"); hold(3.5); mark("end"); snap("gallery-home"); back()
            openTile("player"); mark("show"); hold(3.5); mark("end"); snap("gallery-player"); back()
            closeSheet()
        }

        for style in ["coverflow", "polaroidWall", "radioDial", "nativeElegance", "ticketStubs", "cinematic"] {
            relaunch(["-appearance.homeStyle", style, "-appearance.playerStyle", "cinematic"])
            mark("show"); hold(3); mark("end"); snap("home-\(style)")
        }
        for style in ["vinyl", "glass", "fullBleed", "classic", "typographyFirst", "hiFiStudio", "cinematic"] {
            relaunch(["-appearance.homeStyle", "cinematic", "-appearance.playerStyle", style])
            showPlayer("player-\(style)")
        }
        for theme in ["porcelain", "amethyst", "ocean", "roseQuartz", "midnightInk"] {
            relaunch(["-appearance.homeStyle", "coverflow", "-appearance.playerStyle", "cinematic", "-appearance.theme", theme, "-appearance.background", "themeCanvas"])
            mark("show"); hold(2.5); mark("end"); snap("home-theme-\(theme)")
            showPlayer("theme-\(theme)")
        }

        // The music: lyrics.
        let mini = element("miniPlayer")
        guard mini.waitForExistence(timeout: 5) else { return }
        mini.tap(); hold(1.5)
        let lyrics = app.buttons["nowPlaying.lyrics"]
        if lyrics.waitForExistence(timeout: 5) {
            lyrics.tap(); hold(1.5)
            mark("show"); hold(7); mark("end")
            snap("music-lyrics")
        }
    }

    /// Stills for the collages: every app background behind Home, and every lyrics style with a
    /// song singing. One relaunch per look, as in ``testDemoReelRelaunch``.
    func testDemoStills() {
        let base = ["-appearance.theme", "carbon", "-animated_canvas", "NO", "-last_player_screen", "MAIN"]
        let song = ProcessInfo.processInfo.environment["VELORA_DEMO_SONG"] ?? "As It Was Harry Styles"

        func relaunch(_ look: [String]) {
            app.terminate()
            app.launchArguments = ["-uitesting"] + base + look
            app.launch()
            hold(2.5)
            play(song)
            homeTab()
            hold(1.5)
        }

        // Every background, as the gallery draws them: behind Home's content they barely show.
        relaunch(["-appearance.homeStyle", "coverflow", "-appearance.playerStyle", "cinematic", "-appearance.background", "artworkSilk"])
        if openSheet() {
            openTile("background"); hold(2); snap("bg-gallery-1")
            app.swipeUp(velocity: .slow); hold(1.5); snap("bg-gallery-2")
            back(); closeSheet()
        }
        // Every lyrics style, chosen in the studio as anyone would, then seen with the song singing.
        for layout in ["appleMusic", "cinematic", "minimal", "karaoke", "floatingGlass", "typography", "immersive"] {
            relaunch(["-appearance.homeStyle", "coverflow", "-appearance.playerStyle", "cinematic", "-appearance.background", "artworkSilk"])
            guard openSheet() else { continue }
            openTile("lyrics"); hold(1.5)
            let tile = element("lyricsStyle.layout.\(layout)")
            let first = element("lyricsStyle.layout.appleMusic")
            var drags = 0
            while !(tile.exists && onScreen(tile)) && drags < 6 && first.exists {
                let y = (tile.exists ? tile.frame : first.frame).midY
                let origin = app.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: 330, dy: y)).press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 120, dy: y)))
                hold(0.6); drags += 1
            }
            if tile.exists, onScreen(tile) { tapCentre(tile); hold(1) }
            if layout == "karaoke" { snap("lyrics-studio") }
            back(); closeSheet()
            let mini = element("miniPlayer")
            guard mini.waitForExistence(timeout: 5) else { continue }
            mini.tap(); hold(1.5)
            let lyrics = app.buttons["nowPlaying.lyrics"]
            guard lyrics.waitForExistence(timeout: 5) else { continue }
            lyrics.tap(); hold(6)
            snap("lyrics-\(layout)")
        }
    }

    /// Home Studio already on (from the last run): scroll the custom Home.
    func testHomeStudioScroll() {
        app.terminate()
        app.launchArguments = ["-uitesting", "-appearance.theme", "carbon", "-animated_canvas", "NO"]
        app.launch()
        hold(4)
        snap("scroll-0")
        for i in 1...4 { app.swipeUp(velocity: .slow); hold(2); snap("scroll-\(i)") }
    }

    /// Home Studio: the editor, then the custom Home it builds.
    func testHomeStudioStills() {
        app.terminate()
        app.launchArguments = ["-uitesting", "-appearance.theme", "carbon", "-appearance.background", "artworkSilk", "-animated_canvas", "NO"]
        app.launch()
        hold(3)
        guard openSheet() else { return }
        openTile("home"); hold(1.5)
        let banner = element("homeLayout.studio")
        if banner.waitForExistence(timeout: 8) { banner.tap() }
        _ = element("screen.homeStudio").waitForExistence(timeout: 8)
        hold(1.5)
        snap("studio-editor")
        let toggle = app.switches["homeStudio.enabled"]
        if toggle.waitForExistence(timeout: 5) { toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap(); hold(1) }
        let discover = app.switches["homeStudio.discover.on"]
        if discover.waitForExistence(timeout: 3) || scrollTo(discover) { discover.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); hold(1) }
        snap("studio-editor-on")
        back(); back(); closeSheet(); hold(4)
        snap("studio-home-1")
        app.swipeUp(velocity: .slow); hold(2); snap("studio-home-2")
        app.swipeUp(velocity: .slow); hold(2); snap("studio-home-3")
        app.swipeUp(velocity: .slow); hold(2); snap("studio-home-4")
    }

    private func scrollTo(_ e: XCUIElement) -> Bool {
        for _ in 0..<4 where !(e.exists && onScreen(e)) { app.swipeUp(velocity: .slow); hold(0.6) }
        return e.exists
    }

    private func play(_ query: String) {
        let searchTab = app.tabBars.buttons.element(boundBy: 3)
        guard searchTab.waitForExistence(timeout: 15) else { return }
        searchTab.tap()
        let field = app.textFields["search.field"]
        guard field.waitForExistence(timeout: 10) else { return }
        field.tap()
        field.typeText(query + "\n")
        let row = element("songRow")
        guard row.waitForExistence(timeout: 30) else { return }
        row.tap()
        _ = app.staticTexts["miniPlayer.title"].waitForExistence(timeout: 20)
    }

    /// Opens Appearance, then a gallery, and picks one choice in it (marked for the edit).
    private func choose(tile: String, item: String) {
        guard openSheet() else { return }
        openTile(tile)
        tapScrolling(item)
        mark("pick"); hold(1.4); mark("pickend")
        back()
        closeSheet()
    }

    // MARK: - Tour helpers

    private func mark(_ what: String) { print("REELMARK \(what) \(Date().timeIntervalSince1970)") }

    private func homeTab() {
        let tab = app.tabBars.buttons.element(boundBy: 0)
        if tab.exists { tab.tap() }
    }

    private func openSheet() -> Bool {
        homeTab()
        let palette = app.buttons["home.appearance"]
        guard palette.waitForExistence(timeout: 10) else { return false }
        palette.tap()
        hold(1.5)
        return true
    }

    private func closeSheet() {
        app.navigationBars.buttons["Done"].firstMatch.tap()
        hold(1.2)
    }

    private func applyPack(_ pack: String) {
        let card = element("pack.\(pack)")
        var drags = 0
        while !onScreen(card) && drags < 12 {
            let leftOfScreen = card.exists && card.frame.maxX < 0
            let from = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: leftOfScreen ? 70 : 330, dy: 240))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: leftOfScreen ? 150 : -150, dy: 0)))
            hold(0.3)
            drags += 1
        }
        guard onScreen(card) else { return }
        tapCentre(card)
        hold(1.2)
    }

    /// Home in the current look, held for the camera (and scrolled a little if asked).
    private func showHome(_ name: String, scroll: Bool) {
        homeTab()
        hold(0.8)
        mark("show")
        hold(2.5)
        if scroll {
            app.swipeUp(velocity: .slow); hold(1.8)
            app.swipeDown(velocity: .slow); hold(1.2)
        }
        mark("end")
        snap("home-\(name)")
    }

    private func showPlayer(_ name: String) {
        let mini = element("miniPlayer")
        guard mini.waitForExistence(timeout: 5) else { return }
        mini.tap()
        hold(1)
        mark("show")
        hold(3.5)
        mark("end")
        snap("player-\(name)")
        closePlayer()
    }

    // MARK: - Helpers

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func hold(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func openTile(_ id: String) {
        let tile = element("appearanceSheet.\(id)")
        var swipes = 0
        while !onScreen(tile) && swipes < 6 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        guard onScreen(tile) else { return }
        tile.tap()
        hold(1.8)
    }

    /// Taps a gallery choice, scrolling down to it first (and back up after, for the next one).
    private func tapScrolling(_ id: String) {
        let item = element(id)
        guard item.waitForExistence(timeout: 5) else { return }
        var swipes = 0
        while !onScreen(item) && swipes < 8 {
            // Up or down, whichever side of the screen the choice is on.
            if item.frame.midY < app.windows.firstMatch.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
            swipes += 1
        }
        if onScreen(item) { item.tap() }
    }

    /// Wholly inside the screen, clear of the status bar and the home indicator.
    private func onScreen(_ e: XCUIElement) -> Bool {
        guard e.exists else { return false }
        let f = e.frame, screen = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 60)
        return !f.isEmpty && screen.contains(f)
    }

    private func tapCentre(_ e: XCUIElement) {
        let f = e.frame
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
    }

    private func back() {
        let button = app.navigationBars.buttons.element(boundBy: 0)
        if button.exists { button.tap() }
        hold(1.5)
    }

    private func closePlayer() {
        app.swipeDown(velocity: .fast)
        hold(1.5)
    }
}
