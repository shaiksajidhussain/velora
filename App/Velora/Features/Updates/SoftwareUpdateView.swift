import SwiftUI

// Settings → Software Update (Android: SoftwareUpdatePage.kt). Built from the same groups and
// rows as the rest of Settings, so themes, backgrounds, fonts and Experience Packs restyle it.

/// AltStore and SideStore open with their URL schemes; the IPA and the download page open in Safari.
/// Nothing is installed by VELORA itself (iOS doesn't allow it without the App Store).
struct UpdateInstallActions {
    let offer: UpdateOffer
    let openURL: OpenURLAction

    func altStore() { open("altstore://", fallback: offer.releaseURL) }
    func sideStore() { open("sidestore://", fallback: offer.releaseURL) }
    func ipa() { openURL(offer.downloadURL) }
    func page() { openURL(offer.releaseURL) }

    private func open(_ scheme: String, fallback: URL) {
        guard let url = URL(string: scheme) else { return }
        openURL(url) { accepted in if !accepted { openURL(fallback) } }
    }
}

struct SoftwareUpdateView: View {
    @State private var checker = UpdateChecker.shared
    @State private var history: [UpdateHistoryItem] = []
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var checker = checker
        List {
            Section {
                VStack(spacing: 6) {
                    VeloraLogo(size: 64)
                    Text("VELORA \(UpdateChecker.installedVersion)").font(.inter(22, .medium, relativeTo: .title2))
                    Text("Build \(UpdateChecker.installedBuild) · \(statusText)")
                        .font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            if checker.status == .disabled {
                SettingsGroup(footer: "This build has no update server. New versions are on the VELORA website and in AltStore or SideStore.") {
                    SettingsRow(symbol: "safari", title: "Open Releases on GitHub") {
                        openURL(URL(string: "https://github.com/shaiksajidhussain/velora/releases")!)
                    }
                }
            } else {
                if let offer = checker.latest { available(offer) }

                SettingsGroup(footer: failure) {
                    SettingsRow(symbol: "arrow.clockwise", title: checker.status == .checking ? "Checking…" : "Check for Updates",
                                subtitle: checker.lastChecked.map { "Last checked \($0.formatted(date: .abbreviated, time: .shortened))" },
                                enabled: checker.status != .checking) {
                        Task { await checker.check(manual: true) }
                    }
                }

                SettingsGroup(header: "Channel", footer: channelFooter) {
                    Picker("Channel", selection: $checker.channel) {
                        Text("Stable").tag("stable")
                        Text("Beta").tag("beta")
                        Text("Alpha").tag("alpha")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: checker.channel) { _, _ in
                        Task { await checker.check(manual: true); history = await checker.history() }
                    }
                }

                SettingsGroup(header: "Automatic checks",
                              footer: "One small request on launch and every few hours while VELORA is open, and in the background when iOS allows. Never in Low Power Mode, and never during playback changes.") {
                    SettingsToggleRow(symbol: "clock.arrow.circlepath", title: "Check Automatically", isOn: $checker.autoCheck)
                    SettingsToggleRow(symbol: "wifi", title: "Wi-Fi Only", subtitle: "Automatic checks wait for Wi-Fi", isOn: $checker.wifiOnly)
                }

                if !history.isEmpty {
                    SettingsGroup(header: "Release history") {
                        ForEach(history.prefix(12)) { h in
                            SettingsRow(symbol: "clock", title: "VELORA \(h.version)",
                                        subtitle: ["Build \(h.build)", h.channel == "stable" ? nil : h.channel.capitalized,
                                                   h.date?.formatted(date: .abbreviated, time: .omitted)].compactMap { $0 }.joined(separator: " · "),
                                        value: h.build == UpdateChecker.installedBuild ? "Installed" : nil) {
                                openURL(h.releaseURL)
                            }
                        }
                    }
                }

                SettingsGroup(header: "How updating works") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach([
                            "VELORA is installed with AltStore or SideStore, which sign it with your own Apple ID. Add the VELORA source in either app and updates appear there.",
                            "Updating through the same app and Apple ID keeps your library and settings.",
                            "With a free Apple ID, apps need refreshing every 7 days and only 3 sideloaded apps can be active at once. AltStore and SideStore refresh for you.",
                            "If an update won't install, refresh VELORA in AltStore or SideStore first, or download the IPA from the website.",
                        ], id: \.self) { Text("•  \($0)").font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary) }
                    }
                }
            }
        }
        .settingsGroupList()
        .navigationTitle(L10n.softwareUpdate)
        .navigationBarTitleDisplayMode(.inline)
        .task { history = await checker.history() }
    }

    @ViewBuilder private func available(_ offer: UpdateOffer) -> some View {
        let actions = UpdateInstallActions(offer: offer, openURL: openURL)
        SettingsGroup(header: "Available", footer: offer.blockedReason) {
            VStack(alignment: .leading, spacing: 6) {
                Text("VELORA \(offer.version)").font(.inter(17, .medium, relativeTo: .body))
                Text([offer.detail, offer.date?.formatted(date: .abbreviated, time: .omitted)].compactMap { $0 }.joined(separator: " · "))
                    .font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
                ForEach(offer.highlights, id: \.self) { Text("•  \($0)").font(.inter(15, .regular, relativeTo: .subheadline)) }
            }
            if offer.blockedReason == nil {
                SettingsRow(symbol: "square.and.arrow.down", title: "Update in AltStore", action: actions.altStore)
                SettingsRow(symbol: "square.and.arrow.down.on.square", title: "Update in SideStore", action: actions.sideStore)
                SettingsRow(symbol: "arrow.down.doc", title: "Download IPA", subtitle: "SHA-256 \(offer.sha256.prefix(16))…", action: actions.ipa)
            }
            SettingsRow(symbol: "safari", title: "Open Download Page", action: actions.page)
        }
        if !offer.notes.isEmpty {
            SettingsGroup(header: "What's new") {
                Text((try? AttributedString(markdown: offer.notes, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(offer.notes))
                    .font(.inter(15, .regular, relativeTo: .subheadline))
            }
        }
    }

    private var statusText: String {
        switch checker.status {
        case .disabled: "Updates aren't set up in this build"
        case .checking: "Checking…"
        case .upToDate: "Up to date"
        case .available: checker.latest.map { "VELORA \($0.version) is available" } ?? "Up to date"
        case .failed: "Couldn't check"
        case .idle: checker.latest.map { "VELORA \($0.version) is available" } ?? "Not checked yet"
        }
    }

    private var failure: String? {
        if case .failed(let message) = checker.status { message } else { nil }
    }

    private var channelFooter: String {
        switch checker.channel {
        case "beta": "Beta: the next release while it's nearly done. Stable releases still arrive."
        case "alpha": "Alpha: the newest work in progress, for testers. Expect bugs."
        default: "Stable: finished releases. Recommended."
        }
    }
}

/// The launch notice (Android: UpdateAvailableDialog): logo, version, highlights, size and actions.
struct UpdateSheet: View {
    let offer: UpdateOffer
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let actions = UpdateInstallActions(offer: offer, openURL: openURL)
        ScrollView {
            VStack(spacing: 14) {
                VeloraLogo(size: 72).padding(.top, 28)
                Text("VELORA \(offer.version)").font(.inter(28, .semibold, relativeTo: .title))
                Text(offer.detail).font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                if !offer.highlights.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(offer.highlights, id: \.self) { h in
                            Label(h, systemImage: "sparkle").font(.inter(17, .regular, relativeTo: .body))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                if let reason = offer.blockedReason {
                    Text(reason).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                } else {
                    Button { actions.altStore(); dismiss() } label: {
                        // Dark text: the theme sets every label to the accent, which vanished on the accent fill.
                        Text("Update in AltStore").fontWeight(.semibold).foregroundStyle(.black.opacity(0.85)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    HStack {
                        Button("SideStore") { actions.sideStore(); dismiss() }
                        Button("Download IPA") { actions.ipa(); dismiss() }
                    }
                    .buttonStyle(.bordered)
                }
                Button("Remind Me Later") { UpdateChecker.shared.remindLater(); dismiss() }
                    .padding(.top, 4)
                if !offer.required {
                    Button("Skip This Version") { UpdateChecker.shared.skip(offer); dismiss() }
                        .font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(offer.required)
    }
}
