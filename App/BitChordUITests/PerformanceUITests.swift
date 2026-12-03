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
        scrollHome(["-appearance.theme", "pureLiquid", "-appearance.background", "silkMotion", "-appearance.homeStyle", "pureLiquid"])
    }

    func testHomeScrollAuroraFlow() {
        scrollHome(["-appearance.theme", "auroraFlow", "-appearance.background", "livingAurora", "-appearance.homeStyle", "auroraFlow"])
    }

    func testHomeScrollLivingCinema() {
        scrollHome(["-appearance.theme", "livingCinema", "-appearance.background", "artworkFusion", "-appearance.homeStyle", "livingCinema"])
    }

    func testLibraryScrollLiquidGlass() {
        let app = launch(["-appearance.theme", "pureLiquid", "-appearance.background", "silkMotion", "-appearance.libraryAppearance", "liquidGlass"])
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
}
