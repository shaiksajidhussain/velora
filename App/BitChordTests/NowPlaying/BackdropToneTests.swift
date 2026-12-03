@testable import BitChord
import Theming
import XCTest

final class BackdropToneTests: XCTestCase {
    private func color(_ r: Double, _ g: Double, _ b: Double) -> ThemeColor { ThemeColor(red: r, green: g, blue: b) }

    func testBeigeAndBrownAreMuddy() {
        XCTAssertEqual(BackdropTone(colors: [color(0.82, 0.74, 0.62), color(0.55, 0.45, 0.33)]).kind, .muddy)
        XCTAssertEqual(BackdropTone(colors: [color(0.40, 0.30, 0.22)]).kind, .muddy)
    }

    func testGreyIsMuddy() {
        XCTAssertEqual(BackdropTone(colors: [color(0.5, 0.5, 0.5), color(0.2, 0.2, 0.21)]).kind, .muddy)
    }

    func testSaturatedColoursAreVivid() {
        XCTAssertEqual(BackdropTone(colors: [color(0.1, 0.3, 0.9), color(0.6, 0.1, 0.8)]).kind, .vivid)
        XCTAssertGreaterThan(BackdropTone(colors: [color(0.9, 0.1, 0.2)]).saturationScale, 1)
    }

    func testOnlyMudGetsTheGlow() {
        XCTAssertGreaterThan(BackdropTone(colors: [color(0.6, 0.5, 0.4)]).glow, 0)
        XCTAssertEqual(BackdropTone(colors: [color(0.1, 0.3, 0.9)]).glow, 0)
        XCTAssertEqual(BackdropTone(colors: [color(0.6, 0.5, 0.4)]).neutralised.saturationScale, 1)
    }
}
