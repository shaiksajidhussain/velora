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
        scrollHome(["-appearance.theme", "midnight", "-appearance.background", "themeCanvas", "-appearance.homeStyle", "signature"])
    }

    func testHomeScrollPureLiquid() {
        scrollHome(["-appearance.theme", "pureLiquid", "-appearance.background", "silk", "-appearance.homeStyle", "pureLiquid"])
    }

    func testHomeScrollAuroraFlow() {
        scrollHome(["-appearance.theme", "auroraFlow", "-appearance.background", "livingAurora", "-appearance.homeStyle", "auroraFlow"])
    }

    func testHomeScrollLivingCinema() {
        scrollHome(["-appearance.theme", "livingCinema", "-appearance.background", "artworkAdaptive", "-appearance.homeStyle", "livingCinema"])
    }

    func testLibraryScrollLiquidGlass() {
        let app = launch(["-appearance.theme", "pureLiquid", "-appearance.background", "silk", "-appearance.libraryAppearance", "liquidGlass"])
        app.tabBars.firstMatch.buttons["Library"].tap()
        sleep(3)
        let scroll = app.scrollViews.firstMatch
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: Self.options) {
            scroll.swipeUp(velocity: .fast)
            scroll.swipeDown(velocity: .fast)
        }
    }

    func testTabSwitchingWithAurora() {
        let app = launch(["-appearance.theme", "auroraFlow", "-appearance.background", "livingAurora"])
        let tabs = app.tabBars.firstMatch.buttons
        measure(metrics: [XCTClockMetric(), XCTCPUMetric(application: app)], options: Self.options) {
            for i in [1, 2, 0] where tabs.count > i {
                tabs.element(boundBy: i).tap()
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
        playing(["-appearance.theme", "midnight", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "cinematic"])
    }

    func testPlayingClassic() {
        playing(["-appearance.theme", "midnight", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "classic"])
    }

    func testPlayingNebula() {
        playing(["-appearance.theme", "midnight", "-appearance.playerStyle", "nebulaGlass"])
    }

    func testPlayingVinyl() {
        playing(["-appearance.theme", "midnight", "-appearance.background", "themeCanvas", "-appearance.playerStyle", "vinyl"])
    }
}
