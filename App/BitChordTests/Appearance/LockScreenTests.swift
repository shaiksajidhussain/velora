@testable import BitChord
import CoreGraphics
import XCTest

/// Lock Screen Studio: its options, their storage, packs, and the composer.
@MainActor
final class LockScreenTests: XCTestCase {
    func testEightLooksWithOriginalFirstAndDefault() {
        XCTAssertEqual(LockScreenStyle.allCases, [.originalArtwork, .fullScreen, .cinematic, .pureOLED, .vinyl, .gradient, .artworkAdaptive, .minimal])
        XCTAssertEqual(LockScreenStyle.default, .originalArtwork)
        XCTAssertEqual(LockScreenStyle(stored: "hologram"), .originalArtwork)
        for style in LockScreenStyle.allCases { XCTAssertFalse(style.title.isEmpty || style.summary.isEmpty) }
    }

    func testOptionsPersistResetAndSurviveUnknownValues() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        store.lockScreen = LockScreenOptions(style: .vinyl, animated: false)
        let again = AppearanceStore(defaults: defaults)
        XCTAssertEqual(again.lockScreen, LockScreenOptions(style: .vinyl, animated: false))
        again.reset()
        XCTAssertEqual(again.lockScreen, LockScreenOptions())

        defaults.set(Data(#"{"style":"hologram"}"#.utf8), forKey: AppearanceStore.Key.lockScreen)
        XCTAssertEqual(AppearanceStore(defaults: defaults).lockScreen, LockScreenOptions())
    }

    func testPowerAndMotionRules() {
        let vinyl = LockScreenOptions(style: .vinyl)
        XCTAssertTrue(vinyl.composes(lowPower: false))
        XCTAssertFalse(vinyl.composes(lowPower: true), "Low Power Mode keeps the plain cover")
        XCTAssertFalse(LockScreenOptions().composes(lowPower: false), "Original renders nothing")
        XCTAssertNil(LockScreenArtwork.style(for: vinyl, lowPower: true))
        XCTAssertNotNil(LockScreenArtwork.style(for: vinyl, lowPower: false))
        XCTAssertTrue(vinyl.allowsAnimation(lowPower: false, reduceMotion: false))
        XCTAssertFalse(vinyl.allowsAnimation(lowPower: true, reduceMotion: false))
        XCTAssertFalse(vinyl.allowsAnimation(lowPower: false, reduceMotion: true))
        XCTAssertFalse(LockScreenOptions(animated: false).allowsAnimation(lowPower: false, reduceMotion: false))
    }

    func testEachLookIdIsDistinct() {
        let ids = LockScreenStyle.allCases.compactMap { LockScreenArtwork.style(for: LockScreenOptions(style: $0), lowPower: false)?.id }
        XCTAssertEqual(ids.count, 7)
        XCTAssertEqual(Set(ids).count, 7)
    }

    func testTheComposerDrawsEveryLookSquareAndLeavesOriginalAlone() throws {
        let cover = LockScreenPreviewCover.sample
        XCTAssertNil(LockScreenArtworkComposer.compose(cover, style: .originalArtwork))
        for style in LockScreenStyle.allCases where style != .originalArtwork {
            let image = try XCTUnwrap(LockScreenArtworkComposer.compose(cover, style: style, side: 200), style.title)
            XCTAssertEqual(image.width, 200)
            XCTAssertEqual(image.height, 200)
        }
        XCTAssertEqual(LockScreenArtworkComposer.compose(cover, style: .vinyl)?.width, LockScreenArtworkComposer.side)
    }

    func testPureOLEDCornersAreTrueBlack() throws {
        let image = try XCTUnwrap(LockScreenArtworkComposer.compose(LockScreenPreviewCover.sample, style: .pureOLED, side: 100))
        var pixel = [UInt8](repeating: 255, count: 4)
        let ctx = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 100, height: 100))  // the pixel at (0,0) is the corner
        XCTAssertEqual(Array(pixel.prefix(3)), [0, 0, 0])
    }

    /// Full Screen keeps the cover itself at the top and fades it out at the foot.
    func testFullScreenKeepsTheCoverAtTheTopAndFadesTheFoot() throws {
        let cover = LockScreenPreviewCover.sample
        let plain = try pixels(cover, side: 100)
        let full = try pixels(try XCTUnwrap(LockScreenArtworkComposer.compose(cover, style: .fullScreen, side: 100)), side: 100)
        // Row 5 from the top: the cover, untouched.
        for x in [10, 50, 90] {
            let i = (5 * 100 + x) * 4
            for c in 0..<3 { XCTAssertEqual(Int(full[i + c]), Int(plain[i + c]), accuracy: 3, "x \(x)") }
        }
        // The bottom row differs from the cover's own (the blurred, shaded wash shows there).
        let foot = (98 * 100 + 50) * 4
        XCTAssertGreaterThan((0..<3).map { abs(Int(full[foot + $0]) - Int(plain[foot + $0])) }.max()!, 0)
    }

    /// RGBA bytes, top row first.
    private func pixels(_ image: CGImage, side: Int) throws -> [UInt8] {
        var data = [UInt8](repeating: 0, count: side * side * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return data
    }

    func testPacksCarryTheLockScreenAndOldPacksLeaveItAlone() {
        let store = AppearanceStore(defaults: scratchDefaults())
        store.lockScreen = LockScreenOptions(style: .cinematic, animated: false)
        let pack = CustomPack.capture(store, name: "Night")
        XCTAssertEqual(pack.lockScreen, LockScreenOptions(style: .cinematic, animated: false))
        store.lockScreen = LockScreenOptions()
        XCTAssertFalse(pack.matches(store))
        pack.apply(to: store)
        XCTAssertEqual(store.lockScreen.style, .cinematic)
        XCTAssertTrue(pack.matches(store))

        var old = pack
        old.lockScreen = nil
        store.lockScreen = LockScreenOptions(style: .vinyl)
        old.apply(to: store)
        XCTAssertEqual(store.lockScreen.style, .vinyl)
        XCTAssertTrue(old.matches(store))
    }

    func testRandomLeavesTheLockScreenAlone() {
        let store = AppearanceStore(defaults: scratchDefaults())
        store.lockScreen = LockScreenOptions(style: .minimal, animated: false)
        for _ in 0..<10 { RandomLook.apply(to: store) }
        XCTAssertEqual(store.lockScreen, LockScreenOptions(style: .minimal, animated: false))
    }
}
