import BackgroundTasks
import Foundation
import Observation
import UIKit
import UserNotifications

// VELORA's update notices (Android: AppUpdateChecker.kt).
//
// Without a paid Apple Developer account, iOS installs VELORA only through AltStore or SideStore,
// which re-sign it with the person's own Apple ID. So this can find and announce a new version and
// hand over to AltStore, SideStore or the IPA, but never install anything itself: no private API,
// no enterprise certificate, nothing that works around Apple's installation rules.
//
// It asks the website's update service (velora_web /api/updates/ios), which has already checked
// each release's assets, size and SHA-256 and offers only a build above ours; this re-checks the
// bundle id and the build. Checks are light: one small request on launch (at most hourly), every
// `checkIntervalHours` while the app is open, and a background app refresh when iOS grants one.
// Low Power Mode skips automatic checks. Nothing here touches playback.

/// One build the service offers.
struct UpdateOffer: Equatable, Sendable {
    var version: String
    var build: Int
    var channel: String
    var date: Date?
    var minOS: String
    var size: Int64
    var sha256: String
    var downloadURL: URL
    var releaseURL: URL
    var highlights: [String]
    var notes: String
    var required: Bool
    /// The iPhone runs an older iOS than this build needs.
    var blockedReason: String?

    var detail: String {
        var parts = ["Build \(build)", ByteCountFormatter.string(fromByteCount: size, countStyle: .file)]
        if channel != "stable" { parts.append(channel.capitalized) }
        return parts.joined(separator: " · ")
    }
}

struct UpdateHistoryItem: Identifiable, Sendable {
    var id: Int { build }
    var version: String
    var build: Int
    var channel: String
    var date: Date?
    var releaseURL: URL
}

@MainActor
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()
    static let channels = ["stable", "beta", "alpha"]
    static let refreshTaskID = "com.velora.music.update-check"

    enum Status: Equatable {
        case disabled, idle, checking, upToDate, available, failed(String)
    }

    private(set) var status: Status
    /// The newest build on this channel, skipped or not. Settings shows this one.
    private(set) var latest: UpdateOffer?
    private(set) var lastChecked: Date?
    /// Set when a check finds a build the person hasn't skipped or postponed: drives the sheet.
    var prompt: UpdateOffer?

    var channel: String { didSet { save(); latest = nil } }
    var autoCheck: Bool { didSet { save() } }
    var wifiOnly: Bool { didSet { save() } }

    private let defaults = UserDefaults.standard
    private var intervalHours = 12
    private var promptedThisLaunch = false

    /// The service's address: `VELORA_UPDATE_API` in Info.plist (set from the build setting of the
    /// same name, e.g. in Local.xcconfig). Debug builds also take `-velora.updateApi <url>` as a
    /// launch argument, for the simulator against the website's local dev server.
    static var apiBase: String {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: "velora.updateApi"), !override.isEmpty { return override }
        #endif
        let value = (Bundle.main.object(forInfoDictionaryKey: "VELORA_UPDATE_API") as? String) ?? ""
        return value.hasPrefix("$(") ? "" : value
    }

    static var installedVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    static var installedBuild: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }

    private init() {
        channel = UserDefaults.standard.string(forKey: "updates.channel").flatMap { Self.channels.contains($0) ? $0 : nil } ?? "stable"
        autoCheck = UserDefaults.standard.object(forKey: "updates.auto") as? Bool ?? true
        wifiOnly = UserDefaults.standard.bool(forKey: "updates.wifiOnly")
        lastChecked = UserDefaults.standard.object(forKey: "updates.lastChecked") as? Date
        status = Self.apiBase.isEmpty ? .disabled : .idle
    }

    private func save() {
        defaults.set(channel, forKey: "updates.channel")
        defaults.set(autoCheck, forKey: "updates.auto")
        defaults.set(wifiOnly, forKey: "updates.wifiOnly")
    }

    // MARK: Checking

    /// Asks the service. `manual` is Check for Updates: it ignores Auto-check, Low Power Mode,
    /// Wi-Fi only and the launch throttle, and reports failures.
    func check(manual: Bool = false, onWiFi: Bool? = nil) async {
        guard !Self.apiBase.isEmpty else { status = .disabled; return }
        if !manual {
            guard autoCheck, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            if wifiOnly, onWiFi == false { return }
            if let last = lastChecked, Date().timeIntervalSince(last) < 3600 { return }
        }
        status = .checking
        do {
            let offer = try await fetch()
            latest = offer
            status = offer == nil ? .upToDate : .available
            let now = Date()
            lastChecked = now
            defaults.set(now, forKey: "updates.lastChecked")
            if let offer, shouldPrompt(offer), !promptedThisLaunch {
                promptedThisLaunch = true
                prompt = offer
            }
            scheduleBackgroundRefresh()
        } catch {
            status = manual ? .failed(Self.friendly(error)) : (latest == nil ? .idle : .available)
        }
    }

    /// On launch, then every `checkIntervalHours` while the app runs.
    func runPeriodicChecks(onWiFi: @escaping @MainActor () -> Bool?) async {
        while !Task.isCancelled {
            await check(onWiFi: onWiFi())
            try? await Task.sleep(for: .seconds(Double(max(1, min(intervalHours, 168))) * 3600))
        }
    }

    private func fetch() async throws -> UpdateOffer? {
        var c = URLComponents(string: Self.apiBase.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/updates/ios")
        c?.queryItems = [.init(name: "channel", value: channel), .init(name: "build", value: String(Self.installedBuild))]
        guard let url = c?.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError((response as? HTTPURLResponse)?.statusCode == 503 ? .resourceUnavailable : .badServerResponse)
        }
        let answer = try JSONDecoder().decode(Answer.self, from: data)
        if let hours = answer.checkIntervalHours { intervalHours = hours }
        return answer.latest.flatMap {
            Self.offer(from: $0, required: answer.required ?? false, installedBuild: Self.installedBuild,
                       bundleID: Bundle.main.bundleIdentifier ?? "", systemVersion: UIDevice.current.systemVersion)
        }
    }

    /// The pure part of a check, for tests: refuses anything that isn't a newer build of this app.
    nonisolated static func offer(from r: Answer.Release, required: Bool, installedBuild: Int, bundleID: String, systemVersion: String) -> UpdateOffer? {
        guard r.build > installedBuild,
              r.ios?.bundleIdentifier == bundleID,
              r.sha256.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil,
              r.size > 0,
              let download = URL(string: r.downloadUrl), let release = URL(string: r.releaseUrl) ?? URL(string: r.downloadUrl)
        else { return nil }
        #if !DEBUG
        guard download.scheme == "https" else { return nil }
        #endif
        let blocked = systemVersion.compare(r.minOS, options: .numeric) == .orderedAscending
            ? "This version needs iOS \(r.minOS) or later." : nil
        return UpdateOffer(
            version: r.version, build: r.build, channel: r.channel, date: ISO8601DateFormatter().date(from: r.date),
            minOS: r.minOS, size: r.size, sha256: r.sha256, downloadURL: download, releaseURL: release,
            highlights: r.highlights ?? [], notes: r.notes ?? "", required: required, blockedReason: blocked
        )
    }

    func history() async -> [UpdateHistoryItem] {
        guard !Self.apiBase.isEmpty,
              let url = URL(string: Self.apiBase.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/updates/releases?platform=ios&channel=\(channel)"),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let list = try? JSONDecoder().decode(ReleasesAnswer.self, from: data)
        else { return [] }
        let iso = ISO8601DateFormatter()
        return (list.releases["ios"] ?? []).compactMap { r in
            guard let u = URL(string: r.releaseUrl) else { return nil }
            return UpdateHistoryItem(version: r.version, build: r.build, channel: r.channel, date: iso.date(from: r.date), releaseURL: u)
        }
    }

    // MARK: Choices

    private func shouldPrompt(_ offer: UpdateOffer) -> Bool {
        if offer.required { return true }
        if defaults.integer(forKey: "updates.skipped") == offer.build { return false }
        if let until = defaults.object(forKey: "updates.remindUntil") as? Date, until > Date() { return false }
        return true
    }

    func remindLater() {
        defaults.set(Date().addingTimeInterval(24 * 3600), forKey: "updates.remindUntil")
        prompt = nil
    }

    func skip(_ offer: UpdateOffer) {
        defaults.set(offer.build, forKey: "updates.skipped")
        prompt = nil
    }

    // MARK: Background

    /// Asks iOS for a background refresh in about `checkIntervalHours`; iOS decides when (or if).
    func scheduleBackgroundRefresh() {
        guard autoCheck, !Self.apiBase.isEmpty else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
        request.earliestBeginDate = Date().addingTimeInterval(Double(max(6, intervalHours)) * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// The background refresh: check, and post one local notification per new build, only if the
    /// person already allows notifications (this never asks).
    func backgroundRefresh() async {
        await check()
        guard let offer = latest, shouldPrompt(offer), defaults.integer(forKey: "updates.notified") != offer.build else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = "VELORA \(offer.version) is available"
        content.body = offer.highlights.first ?? "Open VELORA to update."
        try? await center.add(UNNotificationRequest(identifier: "velora.update", content: content, trigger: nil))
        defaults.set(offer.build, forKey: "updates.notified")
    }

    nonisolated static func friendly(_ error: Error) -> String {
        switch (error as? URLError)?.code {
        case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost:
            "No connection to the update service. Check your internet connection."
        case .timedOut: "The connection timed out. Try again."
        case .resourceUnavailable: "The update service is unavailable right now. Try again later."
        default: "Couldn't check for updates. Try again later."
        }
    }

    // MARK: Wire format (velora_web server/ota/model.ts)

    struct Answer: Decodable, Sendable {
        struct Release: Decodable, Sendable {
            struct IOS: Decodable, Sendable { var bundleIdentifier: String }
            var version: String
            var build: Int
            var channel: String
            var date: String
            var minOS: String
            var size: Int64
            var sha256: String
            var downloadUrl: String
            var releaseUrl: String
            var highlights: [String]?
            var notes: String?
            var ios: IOS?
        }
        var latest: Release?
        var required: Bool?
        var checkIntervalHours: Int?
    }

    private struct ReleasesAnswer: Decodable {
        var releases: [String: [Answer.Release]]
    }
}
