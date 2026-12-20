import Foundation

/// The design the widgets draw in, written by the app into the App Group.
struct WidgetStyle: Codable, Hashable {
    /// "dot" or "brutal"; nil when neither design line is on (Now playing then keeps the cover look).
    var line: String?
    var canvas: UInt32
    var elevated: UInt32
    var accent: UInt32
    var light: Bool

    static let plain = WidgetStyle(line: nil, canvas: 0x101012, elevated: 0x1F1F23, accent: 0xFF3B41, light: false)
    static let defaultsKey = "widget_style"
}

/// What the Library and Monthly Pulse widgets show. The widget can't read the app's library or
/// listening history, so the app writes this when it goes to the background and when Home loads.
struct WidgetLibrary: Codable, Hashable {
    struct Mix: Codable, Hashable {
        var title: String
        var link: URL
        var artworkFileName: String?
    }

    struct Track: Codable, Hashable {
        var videoId: String
        var title: String
        var artist: String
        var artworkFileName: String?
    }

    var downloadCount = 0
    var mixes: [Mix] = []
    /// `yyyy-MM` of the figures below, so last month's aren't shown as this month's.
    var month = ""
    var minutes: Int64 = 0
    var plays = 0
    var topArtist: String?
    var topTracks: [Track] = []

    static let defaultsKey = "widget_library"

    static func monthKey(_ date: Date = Date()) -> String {
        let parts = Calendar.current.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }
}

enum WidgetStore {
    static func load<Value: Decodable>(_ type: Value.Type, _ key: String, from defaults: UserDefaults? = NowPlayingSnapshot.sharedDefaults) -> Value? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    /// Writes `value`; returns whether it differs from what was there (the widgets need a redraw).
    @discardableResult
    static func save<Value: Codable & Equatable>(_ value: Value, _ key: String, to defaults: UserDefaults? = NowPlayingSnapshot.sharedDefaults) -> Bool {
        guard load(Value.self, key, from: defaults) != value, let data = try? JSONEncoder().encode(value) else { return false }
        defaults?.set(data, forKey: key)
        return true
    }

    /// The look every Home Screen widget draws in when it can't be configured one by one (the build for
    /// sideloaders that sign with a borrowed profile): "cover" (the album art) or "theme" (the app's design).
    static let lookKey = "widget_look"
    static var look: String { NowPlayingSnapshot.sharedDefaults?.string(forKey: lookKey) ?? "cover" }

    static var style: WidgetStyle { load(WidgetStyle.self, WidgetStyle.defaultsKey) ?? .plain }
    static var library: WidgetLibrary { load(WidgetLibrary.self, WidgetLibrary.defaultsKey) ?? WidgetLibrary() }
}
