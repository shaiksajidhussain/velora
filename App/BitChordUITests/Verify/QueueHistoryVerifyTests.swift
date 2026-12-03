import XCTest

/// Verifies the queue's "Previously played" history (Android v1.8.1, kushagrasinghx/BitChord#167),
/// driven the way a user does it, with a screenshot per step. Run it from the folder that holds
/// `BitChord.xcworkspace`:
/// `xcodebuild test -workspace BitChord.xcworkspace -scheme BitChord -testPlan BitChordE2E
/// -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:BitChordUITests/QueueHistoryVerifyTests`.
/// The history builds from what the drive plays: two songs, so a skip leaves one played row.
/// Streaming on a simulator sometimes never starts; the queue still moves on `next`, so the drive
/// keeps its screenshots either way and a stall shows up in the evidence.
final class QueueHistoryVerifyTests: XCTestCase {
    func testPreviouslyPlayedListedAboveNowPlaying() {
        continueAfterFailure = false
        let app = launchForVerify()

        // The setting persists, so restore it off whatever happens: even an assertion on the
        // condition this drive exists to check must not leave it on for a rerun.
        addTeardownBlock {
            // A fresh launch, so a player or pane left open by a failed step can't hide the top bar.
            app.terminate()
            app.launch()
            self.openSettings(app)
            let row = app.switches.matching(NSPredicate(format: "label CONTAINS %@", "Show queue history")).firstMatch
            var swipes = 0
            while !row.exists && swipes < 14 {
                app.swipeUp()
                swipes += 1
            }
            if row.waitForExistence(timeout: 5), row.value as? String == "1" {
                let knob = row.switches.firstMatch
                if knob.exists { knob.tap() } else { row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap() }
            }
            self.capture(app, "99-settings-restored")
        }
        capture(app, "1-launched")

        // Play the first song out of Search (the user path; queue starts empty under -uitesting).
        app.tabBars.buttons.element(boundBy: 3).tap()
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "search.field is missing")
        field.typeText("daft punk\n")
        let row = app.descendants(matching: .any).matching(identifier: "songRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), "no song row after searching (see 2-search-results)")
        capture(app, "2-search-results")
        row.tap()

        let skipped = app.descendants(matching: .any)
            .matching(identifier: "miniPlayer.title").firstMatch
        XCTAssertTrue(skipped.waitForExistence(timeout: 30), "no mini player after tapping a song (see 3-playing)")
        capture(app, "3-playing")

        // Down the queue once, so the tapped song sits above Now playing.
        app.descendants(matching: .any).matching(identifier: "miniPlayer").firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "screen.nowPlaying").firstMatch.waitForExistence(timeout: 15), "Now Playing did not open")
        app.buttons["nowPlaying.next"].tap()
        capture(app, "4-now-playing-after-next")
        XCTAssertTrue(app.buttons["nowPlaying.queue"].waitForExistence(timeout: 10), "no queue button on Now Playing")

        // The queue, with the setting still off: no "Previously played".
        app.buttons["nowPlaying.queue"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "nowPlaying.queuePanel").firstMatch.waitForExistence(timeout: 10), "the queue panel did not open")
        capture(app, "5-queue-history-off")
        XCTAssertFalse(app.staticTexts["Previously played"].exists, "history is listed while the setting is off")

        // Settings: turn "Show queue history" on (it sits under Playback, so scroll to it). Reached
        // the way a user does, from the top bar: XCUIApplication.open(_:) relaunches the app, and a
        // relaunch under -uitesting starts with an empty queue, so the mini player would be gone.
        openSettings(app)
        let historyRow = app.switches.matching(NSPredicate(format: "label CONTAINS %@", "Show queue history")).firstMatch
        var swipes = 0
        // Slow swipes: the list is lazy, and a fast one can carry the row from below the screen
        // to above it between two checks.
        while !historyRow.exists && swipes < 24 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertTrue(historyRow.waitForExistence(timeout: 10), "the Show queue history row never appeared (see 6-settings)")
        // Existing in the list is not being tappable: the row can sit under the mini player and tab bar, where a
        // tap opens the player instead. Scroll until it is clear of the mini player.
        let miniBar = app.descendants(matching: .any).matching(identifier: "miniPlayer").firstMatch
        swipes = 0
        while miniBar.exists && historyRow.frame.maxY > miniBar.frame.minY - 8 && swipes < 6 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        capture(app, "6-settings")
        // Tap the switch itself, at the row's trailing edge: the row's middle is its label.
        // The inner switch where the row exposes one, else the row's trailing edge; once more if
        // the first tap landed while the list was still settling.
        let on = NSPredicate(format: "value == '1'")
        for _ in 0..<2 where historyRow.value as? String != "1" {
            let knob = historyRow.switches.firstMatch
            if knob.exists { knob.tap() } else { historyRow.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap() }
            _ = XCTWaiter.wait(for: [expectation(for: on, evaluatedWith: historyRow)], timeout: 3)
        }
        XCTAssertEqual(historyRow.value as? String, "1", "Show queue history did not switch on (see 7-settings-toggled)")
        capture(app, "7-settings-toggled")

        // Back to the queue the way a user returns: open the mini player again.
        let mini = app.descendants(matching: .any).matching(identifier: "miniPlayer").firstMatch
        XCTAssertTrue(mini.waitForExistence(timeout: 15), "the mini player is gone after Settings")
        mini.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "screen.nowPlaying").firstMatch.waitForExistence(timeout: 15), "Now Playing did not reopen")
        // The player reopens on the pane it was closed on (last_player_screen), here the queue:
        // tapping the queue button then would close it.
        let panel = app.descendants(matching: .any).matching(identifier: "nowPlaying.queuePanel").firstMatch
        if !panel.waitForExistence(timeout: 3) { app.buttons["nowPlaying.queue"].tap() }
        XCTAssertTrue(panel.waitForExistence(timeout: 10), "the queue panel did not reopen")
        // The panel opens on Now playing by design (Android 59211f2a scrolls to the Now playing
        // row), so the history sits above the viewport, and the lazy list has not made its rows
        // yet: scroll up to reach it, as a user does.
        // Pull on a row inside the list: a pull on the panel's title closes the player instead.
        let history = app.staticTexts["Previously played"]
        let listRow = app.descendants(matching: .any).matching(identifier: "queue.nowPlaying").firstMatch
        var pulls = 0
        while !history.exists && listRow.exists && pulls < 4 {
            listRow.swipeDown(velocity: .slow)
            pulls += 1
        }
        XCTAssertTrue(history.waitForExistence(timeout: 10), "no Previously played heading with the setting on (see 8-queue-history-on)")
        XCTAssertTrue(history.isHittable, "the Previously played heading is not reachable by scrolling up (see 8-queue-history-on)")
        let nowPlayingRow = app.descendants(matching: .any).matching(identifier: "queue.nowPlaying").firstMatch
        if nowPlayingRow.exists {
            XCTAssertLessThan(history.frame.minY, nowPlayingRow.frame.minY, "the history is not above Now playing")
        }
        capture(app, "8-queue-history-on")
    }

    /// Closes Now Playing if it is up, then opens Settings from the top bar's avatar (signed out it
    /// opens Settings; signed in it opens the switcher, whose Settings row does).
    private func openSettings(_ app: XCUIApplication) {
        let close = app.buttons["nowPlaying.close"].firstMatch
        if close.exists {
            close.tap()
            _ = app.descendants(matching: .any).matching(identifier: "screen.nowPlaying").firstMatch.waitForNonExistence(timeout: 5)
        }
        let avatar = app.descendants(matching: .any).matching(identifier: "topBar.account").firstMatch
        XCTAssertTrue(avatar.waitForExistence(timeout: 10), "no account button in the top bar")
        avatar.tap()
        let switcherSettings = app.descendants(matching: .any).matching(identifier: "profiles.settings").firstMatch
        if switcherSettings.waitForExistence(timeout: 2) { switcherSettings.tap() }
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10), "Settings did not open")
    }
}
