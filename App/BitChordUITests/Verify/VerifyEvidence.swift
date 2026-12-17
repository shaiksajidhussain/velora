import XCTest

/// Helpers for the verification drives in this folder, which run in the `BitChordE2E` test plan.
/// Each `capture` keeps a named screenshot in the result bundle, even when the test passes, so a
/// run can be checked by eye in Xcode's test report. Name steps "1-launched", "2-…" so they sort in order.
extension XCTestCase {
    func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The app as a user starts it for a verification drive: `-uitesting` gives an empty queue, and
    /// `arguments` adds a demo mode or deep open (the screens under `Features/` read them, mostly in
    /// `*DebugLaunch.swift` and `*DemoService.swift`).
    /// The default look, pinned in the launch-argument domain (not saved): these checks measure the
    /// original player and screens, and a look left saved on the simulator must not change them.
    static let defaultAppearance = [
        "-appearance.theme", "system", "-appearance.background", "themeCanvas", "-appearance.homeStyle", "monthlyPulse",
        "-appearance.playerStyle", "cinematic", "-appearance.libraryAppearance", "standard", "-appearance.glassIntensity", "standard",
        // Phase 5's choices, at their defaults.
        "-appearance.miniPlayerStyle", "liquidGlass", "-appearance.controlStyle", "classic", "-appearance.controlDensity", "automatic",
        "-appearance.artworkPresentation", "automatic", "-appearance.progress", #"{"style":"thinLine"}"#,
        // The player opens on the artwork: a lyrics or queue pane left open on the simulator would
        // otherwise be restored, and the dock checks would measure the collapsed thumb instead.
        "-last_player_screen", "MAIN",
    ]

    func launchForVerify(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitesting"] + Self.defaultAppearance + arguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "the app did not come to the front")
        return app
    }
}
