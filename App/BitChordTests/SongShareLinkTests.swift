import UIKit
import XCTest
@testable import BitChord

@MainActor
final class SongShareLinkTests: XCTestCase {
    private let url = URL(string: "https://music.youtube.com/watch?v=abc")!

    private func item(for activity: String, copied: inout [URL]) -> Any? {
        var seen: [URL] = []
        let link = SongShareLink(url: url) { seen.append($0) }
        let sheet = UIActivityViewController(activityItems: [link], applicationActivities: nil)
        let item = link.activityViewController(sheet, itemForActivityType: UIActivity.ActivityType(activity))
        copied = seen
        return item
    }

    func testSnapchatGetsNoLinkAndTheLinkIsCopied() {
        var copied: [URL] = []
        XCTAssertNil(item(for: "com.toyopagroup.picaboo.share", copied: &copied))
        XCTAssertEqual(copied, [url])
    }

    func testOtherAppsStillGetTheLink() {
        var copied: [URL] = []
        XCTAssertEqual(item(for: "net.whatsapp.WhatsApp.ShareExtension", copied: &copied) as? URL, url)
        XCTAssertTrue(copied.isEmpty)
    }
}
