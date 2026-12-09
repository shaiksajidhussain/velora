import BitChordCore
import InnerTube
import Observation
import SwiftUI

/// What the listener said not to recommend: songs, albums and playlists hidden from Home and Radio.
/// Kept on this device only; nothing is sent to the YouTube Music account.
@MainActor
@Observable
final class HiddenPicks {
    static let shared = HiddenPicks()
    private static let key = "home.hiddenPicks"

    private(set) var ids: Set<String>
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        ids = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func hide(_ id: String) {
        guard !id.isEmpty else { return }
        ids.insert(id)
        defaults.set(Array(ids), forKey: Self.key)
    }

    func restoreAll() {
        ids = []
        defaults.removeObject(forKey: Self.key)
    }

    func visible(_ items: [ShelfItem]) -> [ShelfItem] {
        ids.isEmpty ? items : items.filter { item in
            !(item.videoId.map(ids.contains) ?? false) && !(item.browseId.map(ids.contains) ?? false)
        }
    }

    /// The shelves without hidden cards; a shelf left with nothing goes too.
    func visible(_ shelves: [HomeShelf]) -> [HomeShelf] {
        guard !ids.isEmpty else { return shelves }
        return shelves.compactMap { shelf in
            var shelf = shelf
            let before = shelf.items.count
            shelf.items = visible(shelf.items)
            return shelf.items.isEmpty && before > 0 ? nil : shelf
        }
    }
}
