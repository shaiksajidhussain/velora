import XCTest
@testable import AudioCache

final class FragmentStartPrimerTests: XCTestCase {
    private func number(_ value: Int, _ bytes: Int) -> [UInt8] {
        (0..<bytes).reversed().map { UInt8((value >> ($0 * 8)) & 0xff) }
    }

    private func box(_ type: String, _ body: [UInt8]) -> [UInt8] {
        number(body.count + 8, 4) + Array(type.utf8) + body
    }

    /// A version 0 `sidx` listing fragments of these sizes.
    private func sidx(_ sizes: [Int]) -> [UInt8] {
        var body = [UInt8](repeating: 0, count: 4) + number(1, 4) + number(1_000, 4) + number(0, 4) + number(0, 4)
        body += number(0, 2) + number(sizes.count, 2)
        for size in sizes { body += number(size, 4) + number(10_000, 4) + number(0, 4) }
        return box("sidx", body)
    }

    func testEveryFragmentsOpeningIsListed() {
        let head = box("ftyp", [0, 0, 0, 0]) + box("moov", [UInt8](repeating: 0, count: 20)) + sidx([100_000, 90_000, 5_000])
        let first = Int64(head.count)
        XCTAssertEqual(FragmentStartPrimer.index(Data(head), length: first + 195_000), .windows([
            first..<first + 4_096,
            first + 100_000..<first + 104_096,
            first + 190_000..<first + 194_096,
        ]))
    }

    func testAnIndexCutOffAsksForTheRestOfIt() {
        let ftyp = box("ftyp", [0, 0, 0, 0])
        let index = sidx([10, 10])
        XCTAssertEqual(FragmentStartPrimer.index(Data(ftyp + index.prefix(20)), length: 1_000), .needs(ftyp.count + index.count))
    }

    func testAFileWithoutAnIndexIsLeftAlone() {
        let head = box("ftyp", [0, 0, 0, 0]) + box("moov", [0, 0, 0, 0]) + box("moof", [0, 0, 0, 0])
        XCTAssertNil(FragmentStartPrimer.index(Data(head), length: 1_000))
        XCTAssertNil(FragmentStartPrimer.index(Data(), length: 1_000))
    }

    func testAnIndexReachingPastTheFileIsRefused() {
        let head = box("ftyp", [0, 0, 0, 0]) + sidx([5_000, 5_000])
        XCTAssertNil(FragmentStartPrimer.index(Data(head), length: 2_000))
    }
}
