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

    /// The entitlements as a code signature stores them: a plain XML plist among binary blobs.
    private func signedBinary(groups: [String]) throws -> Data {
        let body = try PropertyListSerialization.data(fromPropertyList: ["com.apple.security.application-groups": groups], format: .xml, options: 0)
        return Data(repeating: 0xCF, count: 5_000) + Data([0xFA, 0xDE, 0x71, 0x71, 0, 0, 1, 0]) + body + Data(repeating: 0, count: 300)
    }

    func testTheGroupSignedIntoTheBinaryBeatsAStaleProfile() throws {
        // A sideloader that renames the group outside the declared name and leaves the old profile (no groups) in place.
        let signed = SharedConstants.appGroups(inSignedBinary: try signedBinary(groups: ["group.7c35b3191c8001aa.1"]))
        XCTAssertEqual(signed, ["group.7c35b3191c8001aa.1"])
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: try profile(groups: []), signed: signed), "group.7c35b3191c8001aa.1")
    }

    func testSignedGroupsPreferTheDeclaredName() {
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: nil, signed: ["group.other", "group.com.velora.music.T1"]), "group.com.velora.music.T1")
    }

    func testABinaryWithoutEntitlementsFallsBack() {
        XCTAssertEqual(SharedConstants.appGroups(inSignedBinary: Data(repeating: 1, count: 2_000)), [])
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: nil, signed: []), "group.com.velora.music")
    }

    func testTargetsWithTheSameGroupsChooseTheSameOne() {
        // The app and an extension list the same groups in different orders: both pick the same.
        let app = ["group.z", "group.a"], widget = ["group.a", "group.z"]
        XCTAssertEqual(SharedConstants.resolvedAppGroup(info: [:], profile: nil, signed: app),
                       SharedConstants.resolvedAppGroup(info: [:], profile: nil, signed: widget))
    }

    func testCandidatesFallBackInOrderWithoutRepeats() throws {
        let list = SharedConstants.appGroupCandidates(info: ["ALTAppGroups": ["group.alt"]], profile: try profile(groups: ["group.alt", "group.p"]),
                                                      signed: ["group.s"])
        XCTAssertEqual(list, ["group.s", "group.alt", "group.p", "group.com.velora.music"])
    }

    func testASignedIdentifierThatNamesAnotherAppIsNotTheBundle() {
        // FlareStore signs every bundle with one borrowed profile.
        XCTAssertFalse(SharedConstants.identityMatches(signedIdentifier: "U4V9KJX3VP.com.velvet4991.honey1329", bundle: "com.velora.music.widget"))
        XCTAssertTrue(SharedConstants.identityMatches(signedIdentifier: "ABCDE12345.com.velora.music.widget", bundle: "com.velora.music.widget"))
        XCTAssertTrue(SharedConstants.identityMatches(signedIdentifier: "ABCDE12345.*", bundle: "com.velora.music.widget"))
        XCTAssertTrue(SharedConstants.identityMatches(signedIdentifier: nil, bundle: "com.velora.music.widget"))
    }

    func testTheApplicationIdentifierIsReadFromTheSignature() throws {
        let body = try PropertyListSerialization.data(fromPropertyList: ["application-identifier": "U4V9KJX3VP.com.velvet4991.honey1329",
                                                                         "com.apple.security.application-groups": ["group.x.1"]], format: .xml, options: 0)
        let binary = Data(repeating: 0xCF, count: 3_000) + body + Data(repeating: 0, count: 100)
        XCTAssertEqual(SharedConstants.entitlements(inSignedBinary: binary)["application-identifier"] as? String, "U4V9KJX3VP.com.velvet4991.honey1329")
        XCTAssertEqual(SharedConstants.appGroups(inSignedBinary: binary), ["group.x.1"])
    }
}
