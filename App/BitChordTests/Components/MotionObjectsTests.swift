import SwiftUI
import XCTest
@testable import BitChord

@MainActor
final class MotionObjectsTests: XCTestCase {
    private func sheet(_ kind: MotionObjectKind, t: Double, side: CGFloat = 96) -> some View {
        Canvas { canvas, size in
            var c = canvas
            let s = min(size.width, size.height)
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: s, y: s)
            MotionArt.draw(kind, in: &c, t: t, ink: .white.opacity(0.85), accent: .orange)
        }
        .frame(width: side, height: side)
        .background(Color.black)
    }

    func testThereAreBetweenTwentyAndThirtyObjects() {
        XCTAssertTrue((20...30).contains(MotionObjectKind.allCases.count), "\(MotionObjectKind.allCases.count)")
        for group in MotionObjectGroup.allCases {
            XCTAssertFalse(MotionObjectKind.allCases.filter { $0.group == group }.isEmpty)
        }
    }

    func testEveryObjectDrawsSomethingAtEveryMoment() throws {
        for kind in MotionObjectKind.allCases {
            for t in [0.0, 1.7, 4.2] {
                let renderer = ImageRenderer(content: sheet(kind, t: t))
                renderer.scale = 1
                let image = try XCTUnwrap(renderer.cgImage, "\(kind)")
                let data = try XCTUnwrap(image.dataProvider?.data as Data?)
                let lit = stride(from: 0, to: data.count, by: 4).reduce(0) { $0 + (data[$1] > 40 || data[$1 + 1] > 40 || data[$1 + 2] > 40 ? 1 : 0) }
                XCTAssertGreaterThan(lit, 30, "\(kind) at \(t) draws almost nothing")
            }
        }
    }

    func testTheSameSeedKeepsItsObject() {
        for spot in [MotionObjectSpot.header, .mix, .radio, .insight, .card, .tile] {
            XCTAssertEqual(MotionObjectKind.pick(seed: "My Supermix", spot: spot), MotionObjectKind.pick(seed: "My Supermix", spot: spot))
            XCTAssertTrue(spot.groups.contains(MotionObjectKind.pick(seed: "x", spot: spot).group))
        }
    }

    /// How long one frame of each object takes to draw, which is what the 20 fps clock pays per object.
    func testAFrameIsCheap() {
        let kinds = MotionObjectKind.allCases
        measure {
            for kind in kinds {
                let renderer = ImageRenderer(content: sheet(kind, t: 2.3, side: 64))
                renderer.scale = 2
                _ = renderer.cgImage
            }
        }
    }

    /// Writes a contact sheet of every object for a look by eye.
    func testWriteContactSheet() throws {
        let kinds = MotionObjectKind.allCases
        let grid = LazyVGrid(columns: Array(repeating: GridItem(.fixed(110), spacing: 6), count: 7), spacing: 6) {
            ForEach(kinds) { self.sheet($0, t: 2.0, side: 110) }
        }
        .padding(8).background(Color.black)
        let renderer = ImageRenderer(content: grid.frame(width: 7 * 116 + 16))
        renderer.scale = 2
        if let png = renderer.uiImage?.pngData() {
            try png.write(to: URL(fileURLWithPath: "/private/tmp/claude-501/s/321236703283/scratchpad/motion-objects.png"))
        }
    }
}
