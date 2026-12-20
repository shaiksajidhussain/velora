import XCTest

/// Phase 3 performance measurements: scroll hitches on Home and Library under several looks, tab
/// switching, opening Now Playing and launch. Run on demand (they are slow); the numbers go into
/// docs/redesign/phase3-experiences/README.md. Simulator numbers are relative, not device numbers.
final class PerformanceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ look: [String], extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = look + extra
        app.launch()
        XCTAssertTrue(app.otherElements["screen.home"].waitForExistence(timeout: 20))
        sleep(4) // the feed and its covers
        return app
    }

    private static let options: XCTMeasureOptions = {
        let o = XCTMeasureOptions()
        o.iterationCount = 3
        return o
    }()

    private func scrollHome(_ look: [String]) {
        let app = launch(look)
        let scroll = app.scrollViews.firstMatch
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric, XCTCPUMetric(application: app)], options: Self.options) {
            scroll.swipeUp(velocity: .fast)
            scroll.swipeUp(velocity: .fast)
            scroll.swipeDown(velocity: .fast)
            scroll.swipeDown(velocity: .fast)
        }
    }

    func testHomeScrollSignatureStatic() {
        scrollHome(["-appearance.theme", "midnightInk", "-appearance.background", "themeCanvas", "-appearance.homeStyle", "monthlyPulse"])
    }

    func testHomeScrollCoverflow() {
        scrollHome(["-appearance.theme", "midnightInk", "-appearance.background", "silk", "-appearance.homeStyle", "coverflow"])
    }

    func testHomeScrollBento() {
        scrollHome(["-appearance.theme", "carbon", "-appearance.background", "liquidMetal", "-appearance.homeStyle", "modularBento"])
    }

    func testHomeScrollCoverStories() {
        scrollHome(["-appearance.theme", "espresso", "-appearance.background", "artworkAdaptive", "-appearance.homeStyle", "coverStories"])
    }

    /// An album or playlist page: the stretching, softening header and the track list scrolling under it.
    func testDetailPageScroll() {
        let app = XCUIApplication()
        app.launchArguments = ["-appearance.homeStyle", "monthlyPulse", "-redesignOpen", "playlist"]
        app.launch()
        sleep(20) // the feed, then the page opening from its first card
        let scroll = app.scrollViews.firstMatch
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric, XCTCPUMetric(application: app)], options: Self.options) {
            scroll.swipeUp(velocity: .fast)
            scroll.swipeUp(velocity: .slow)
            scroll.swipeDown(velocity: .fast)
            scroll.swipeDown(velocity: .slow)
        }
    }

    func testLibraryScrollLiquidGlass() {
        let app = launch(["-appearance.theme", "midnightInk", "-appearance.background", "silk", "-appearance.libraryAppearance", "liquidGlass"])
        app.tabBars.firstMatch.buttons["Library"].tap()
        sleep(3)
        let scroll = app.scrollViews.firstMatch
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: Self.options) {
            scroll.swipeUp(velocity: .fast)
            scroll.swipeDown(velocity: .fast)
        }
    }

    func testTabSwitchingWithSilk() {
        let app = launch(["-appearance.theme", "auroraFlow", "-appearance.background", "silk"])
        let tabs = app.tabBars.firstMatch.buttons
        measure(metrics: [XCTClockMetric(), XCTCPUMetric(application: app)], options: Self.options) {
            for i in [1, 2, 0] where tabs.count > i {
                tabs.element(boundBy: i).tap()
            }
        }
    }

    /// Phase 4 memory: physical memory across repeated navigation (Home scroll, every tab, the
    /// player opened and closed). Each iteration is five rounds; a leak shows as a steady rise.
    func testNavigationMemoryGrowth() {
        let app = launch(["-appearance.theme", "system", "-appearance.background", "themeCanvas", "-appearance.homeStyle", "monthlyPulse"])
        let tabs = app.tabBars.firstMatch.buttons
        let mini = app.descendants(matching: .any).matching(identifier: "miniPlayer").firstMatch
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTMemoryMetric(application: app)], options: options) {
            for _ in 0..<5 {
                app.scrollViews.firstMatch.swipeUp(velocity: .fast)
                app.scrollViews.firstMatch.swipeDown(velocity: .fast)
                for i in [1, 2, 0] where tabs.count > i { tabs.element(boundBy: i).tap() }
                if mini.waitForExistence(timeout: 3) {
                    mini.tap()
                    let close = app.buttons["nowPlaying.close"].firstMatch
                    if close.waitForExistence(timeout: 5) { close.tap() }
                }
            }
        }
    }

    func testLaunch() {
        measure(metrics: [XCTApplicationLaunchMetric()], options: Self.options) {
            XCUIApplication().launch()
        }
    }

    // MARK: Now Playing while playing (Phase 4 baseline)

    /// Opens the player on the queued track, starts it, and measures the app's CPU over 10 s of
    /// playback with nothing touched: the cost of the layout's own drawing while music plays.
    private func playing(_ look: [String]) {
        let app = XCUIApplication()
        app.launchArguments = look + ["-redesignOpenPlayer", "YES"]
        app.launch()
        let play = app.buttons["nowPlaying.playPause"]
        XCTAssertTrue(play.waitForExistence(timeout: 25))
        sleep(2)
        play.tap()
        // Only a measurement of a playing song counts: wait (up to 30 s) for the position to move.
        let scrubber = app.descendants(matching: .any)["nowPlaying.scrubber"]
        let before = scrubber.value as? String
        var after = before
        for _ in 0..<30 where after == before {
            sleep(1)
            after = scrubber.value as? String
        }
        XCTAssertNotEqual(before, after, "the position did not advance: \(before ?? "nil")")
        print("PLAYBACK CHECK \(before ?? "nil") -> \(after ?? "nil")")
        measure(metrics: [XCTCPUMetric(application: app), XCTMemoryMetric(application: app)], options: Self.options) {
            sleep(10)
        }
    }

    func testPlayingCinematic() {
        playing(["-appearance.theme", "midnightInk", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "cinematic"])
    }

    func testPlayingClassic() {
        playing(["-appearance.theme", "midnightInk", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "classic"])
    }

    func testPlayingGlass() {
        playing(["-appearance.theme", "midnightInk", "-appearance.playerStyle", "glass"])
    }

    func testPlayingVinyl() {
        playing(["-appearance.theme", "midnightInk", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "vinyl"])
    }
}
