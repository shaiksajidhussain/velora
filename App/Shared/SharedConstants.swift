import Foundation
import os

/// Code compiled into the app, the widget extension and the Share Extension.
enum SharedConstants {
    /// App Group shared by the app and its extensions (the now-playing snapshot, the share inbox).
    /// Every target runs the same code over its own signature, so they land on the same group.
    static let appGroup: String = {
        let info = Bundle.main.infoDictionary ?? [:]
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }
        let signed = signedAppGroups()
        let candidates = appGroupCandidates(info: info, profile: profile, signed: signed)
        // The first one the system will actually open a container for; else the best guess.
        let opened = candidates.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        let chosen = opened ?? candidates.first ?? declaredAppGroup
        log.notice("""
            app group \(chosen, privacy: .public) for \(Bundle.main.bundleIdentifier ?? "?", privacy: .public);             signed \(signed.joined(separator: ","), privacy: .public); candidates \(candidates.joined(separator: ","), privacy: .public);             container \(opened == nil ? "unavailable" : "open", privacy: .public)
            """)
        return chosen
    }()

    static let declaredAppGroup = "group.com.velora.music"
    private static let log = Logger(subsystem: "com.velora.music", category: "appgroup")

    /// A sideloader re-signs the app with the tester's own Apple ID and renames the group (usually by
    /// adding their team id, or to a name of its own). Under the declared name the app and its widgets
    /// would then each write to their own private storage, so the name actually granted is read, from
    /// the groups signed into the binary first (what the system enforces, whatever the sideloader
    /// did or did not write beside it), then the profile and the AltStore hint.
    static func resolvedAppGroup(info: [String: Any], profile: Data?, signed: [String] = []) -> String {
        appGroupCandidates(info: info, profile: profile, signed: signed).first ?? declaredAppGroup
    }

    /// Every group this process might use, best first and in an order that doesn't depend on which
    /// target is asking: the signed groups (the declared name or its renamed forms first, then the
    /// rest alphabetically), then the AltStore hint and the profile's, then the declared name.
    static func appGroupCandidates(info: [String: Any], profile: Data?, signed: [String] = []) -> [String] {
        func ordered(_ groups: [String]) -> [String] {
            groups.sorted { ($0.hasPrefix(declaredAppGroup) ? 0 : 1, $0) < ($1.hasPrefix(declaredAppGroup) ? 0 : 1, $1) }
        }
        var hinted = info["ALTAppGroups"] as? [String] ?? []
        // The profile is a signed wrapper around a plain property list.
        if let profile,
           let start = profile.range(of: Data("<?xml".utf8)),
           let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
           let plist = try? PropertyListSerialization.propertyList(
               from: profile.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
           let entitlements = plist["Entitlements"] as? [String: Any] {
            hinted += entitlements["com.apple.security.application-groups"] as? [String] ?? []
        }
        var result: [String] = []
        for group in ordered(signed) + ordered(hinted) + [declaredAppGroup] where !result.contains(group) { result.append(group) }
        return result
    }

    /// The App Groups in the entitlements signed into this process's own executable. Empty when they
    /// can't be read (the Simulator, an unsigned build): the other sources then decide.
    static func signedAppGroups() -> [String] {
        guard let url = Bundle.main.executableURL,
              let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return [] }
        return appGroups(inSignedBinary: data)
    }

    /// Finds the entitlements property list the code signature carries (stored as plain XML near the
    /// end of the file) and returns its App Groups.
    static func appGroups(inSignedBinary data: Data) -> [String] {
        let key = Data("com.apple.security.application-groups".utf8)
        // The signature is the tail of the file; the rest is code.
        let tail = max(data.startIndex, data.endIndex - 4_000_000)..<data.endIndex
        var searchEnd = tail.upperBound
        while let hit = data.range(of: key, options: .backwards, in: tail.lowerBound..<searchEnd) {
            searchEnd = hit.lowerBound
            guard let start = data.range(of: Data("<?xml".utf8), options: .backwards, in: tail.lowerBound..<hit.lowerBound),
                  let end = data.range(of: Data("</plist>".utf8), in: hit.upperBound..<data.endIndex),
                  let plist = try? PropertyListSerialization.propertyList(
                      from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
                  let groups = plist["com.apple.security.application-groups"] as? [String] else { continue }
            return groups
        }
        return []
    }

    /// The app's own URL scheme (`CFBundleURLSchemes` in BitChord-Info.plist).
    static let urlScheme = "bitchord"

    /// Opens the full player: the widget's tap target (Android's `PlayerDeepLink.EXTRA_OPEN_PLAYER`).
    static let openPlayerURL = URL(string: "bitchord://player")!

    /// The class the app registers under this Objective-C name to serve the widget's buttons and
    /// Siri. Looked up at run time because the widget and Share Extension are compiled from the same
    /// Shared sources but don't contain it (see ``SystemIntentBridge``).
    static let intentHandlerClassName = "BitChordSystemIntentHandler"
}
