import XCTest
@testable import BitChord

final class AppGroupTests: XCTestCase {
    private func profile(groups: [String]) throws -> Data {
        let plist = ["Entitlements": ["com.apple.security.application-groups": groups]]
        let body = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        return Data([0x30, 0x82, 0x01]) + body + Data([0x00, 0x01])
    }

    func testASideloadersRenamedGroupIsUsed() throws {
        let data = try profile(groups: ["group.com.velora.music.ABCDE12345"])
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: data), "group.com.velora.music.ABCDE12345")
    }

    func testWithoutASignatureTheDeclaredGroupIsUsed() throws {
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: nil), "group.com.velora.music")
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: try profile(groups: [])), "group.com.velora.music")
    }
}
