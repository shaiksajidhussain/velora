import BitChordCore
import Foundation
import Observation

/// Which Home sections the listener has put in their own order or taken off, by shelf title.
/// Edit home writes it; Home reads it. A shelf that is new to the feed has no place yet and
/// follows the arranged ones, in the order the feed gave it.
@MainActor
@Observable
final class HomeLayoutPrefs {
    static let shared = HomeLayoutPrefs()
    private static let orderKey = "home.shelfOrder"
    private static let hiddenKey = "home.shelfHidden"

    private(set) var order: [String]
    private(set) var hidden: Set<String>
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        order = defaults.stringArray(forKey: Self.orderKey) ?? []
        hidden = Set(defaults.stringArray(forKey: Self.hiddenKey) ?? [])
    }

    var isCustomised: Bool { !order.isEmpty || !hidden.isEmpty }

    /// The shelves as the listener arranged them, without the ones they removed.
    func arranged(_ shelves: [HomeShelf]) -> [HomeShelf] {
        guard isCustomised else { return shelves }
        let shown = shelves.filter { !hidden.contains($0.title) }
        let place = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        // Stable: known shelves by their saved place, the rest after them in feed order.
        return shown.enumerated().sorted { lhs, rhs in
            let l = place[lhs.element.title] ?? Int.max, r = place[rhs.element.title] ?? Int.max
            return l == r ? lhs.offset < rhs.offset : l < r
        }.map(\.element)
    }

    /// Saves the sheet's order (every shelf the feed has, shown ones first) and what is removed.
    func save(shown: [String], removed: [String]) {
        order = shown + removed
        hidden = Set(removed)
        defaults.set(order, forKey: Self.orderKey)
        defaults.set(Array(hidden), forKey: Self.hiddenKey)
    }

    func reset() {
        order = []
        hidden = []
        defaults.removeObject(forKey: Self.orderKey)
        defaults.removeObject(forKey: Self.hiddenKey)
    }
}
