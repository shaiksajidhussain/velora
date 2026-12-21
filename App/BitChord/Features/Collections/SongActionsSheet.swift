import BitChordCore
import Downloads
import InnerTube
import Playback
import PlaybackPolicy
import SwiftUI
import Theming
import UIKit

/// The song menu (ports ui/components/SongActionsSheet.kt, with the callbacks MainActivity.kt wires
/// into it).
///
/// Painted in the track's own colours. From the top: the track; the player's version rows (revert /
/// upgrade quality, song ↔ video — only for the playing track opened from the player); the account
/// rows (like, dislike, add to playlist, remove from this playlist on an editable playlist page) —
/// hidden signed out and for a file on the device, which has no YouTube identity to rate; the
/// download row carrying the download's whole life; start radio, play next, add to queue; open
/// album and open artist when the track knows them (resolved on the fly from the player); the
/// player's sleep timer and lyrics offset; share; and the player's copy-log row.
struct SongActionsSheet: View {
    let song: Song

    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var pickingSleepTimer = false
    @State private var links: Song?
    @State private var resolvingLinks = false
    @State private var sharePayload: SongSharePayload?
    @State private var preparingShare = false

    private var store: CollectionsStore { CollectionsStore.shared(for: model) }

    /// "Opened from the player": the player is up and this is its track. Only that copy of the menu
    /// carries the player's rows (sleep timer, lyrics offset, versions, the log).
    private var fromPlayer: Bool {
        model.router.nowPlaying.isPresented && player.currentSong?.videoId == song.videoId
    }

    /// A local file or a finished download has no YouTube identity to rate, save, fetch again or
    /// share a link for.
    private var isOffline: Bool { song.localUri != nil }

    private var albumId: String? { nonEmpty(song.albumId) ?? nonEmpty(links?.albumId) }
    private var artistId: String? { nonEmpty(song.artistId) ?? nonEmpty(links?.artistId) }

    var body: some View {
        ArtworkPaletteReader(artwork: song.thumbnailUrl, artPixels: ArtworkSize.row) { palette in
            ScrollView {
                VStack(spacing: 0) {
                    if pickingSleepTimer {
                        SleepTimerPicker(accent: palette.accentColor, divider: palette.dividerColor) { pickingSleepTimer = false }
                    } else {
                        rows(palette: palette)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .presentationBackground { TintedSheetBackground(artwork: song.thumbnailUrl, palette: palette) }
            .presentationDragIndicator(.visible)
            .tint(palette.accentColor)
        }
        .task(id: song.videoId) {
            // The rating the menu shows is refreshed from YouTube as it opens.
            await store.loadSongMenu(song.videoId)
        }
        .task(id: song.videoId) { await resolveLinksIfNeeded() }
        .sheet(item: $sharePayload) { payload in
            SongShareActivity(payload: payload)
        }
        .onDisappear {
            // A failure is worth stating once, not again next week.
            if case .failed = store.service.downloadState(song.videoId) { store.service.dismissDownloadFailure(song.videoId) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sheet.songActions")
        .inAppLayoutDirection()
    }

    @ViewBuilder
    private func rows(palette: ArtworkPalette) -> some View {
        SheetTrackHeader(song: song, subtitleColor: palette.onBackgroundVariantColor)
        SheetDivider(color: palette.dividerColor)

        versionRows(palette: palette)
        canvasRow(palette: palette)

        if store.service.isSignedIn && !isOffline {
            let status = player.likeStatus(of: song)
            let liked = status == .like
            let disliked = status == .dislike
            SheetActionRow(symbol: liked ? AppSymbol.heartFilled : AppSymbol.heart, label: liked ? L10n.removeFromLiked : L10n.like,
                           tint: liked ? palette.accentColor : nil, accent: palette.accentColor, identifier: "songActions.like") {
                // The sheet stays up for a rating: it shows the new state in place.
                Haptics.shared.play(liked ? .toggleOff : .toggleOn)
                let next = player.toggleLike(song)
                Task { await store.ratingChanged(song.videoId, from: status, to: next) }
            }
            SheetActionRow(symbol: disliked ? AppSymbol.dislikeFilled : AppSymbol.dislike,
                           label: disliked ? L10n.undoDislike : L10n.dislike,
                           tint: disliked ? palette.accentColor : nil, accent: palette.accentColor, identifier: "songActions.dislike") {
                Haptics.shared.play(disliked ? .toggleOff : .toggleOn)
                // Disliking the song that is playing skips it (the player's DislikeSkipPolicy).
                let next = player.toggleDislike(song)
                Task { await store.ratingChanged(song.videoId, from: status, to: next) }
            }
            SheetActionRow(symbol: AppSymbol.playlistAdd, label: L10n.addToPlaylist, accent: palette.accentColor,
                           identifier: "songActions.addToPlaylist") {
                // The picker is the next step, replacing this sheet rather than stacking on it.
                model.router.present(.playlistPicker([song]))
            }
            if let editable = editablePlaylist {
                SheetActionRow(symbol: "text.badge.minus", label: L10n.removeFromPlaylist, accent: palette.accentColor,
                               identifier: "songActions.removeFromPlaylist") {
                    close()
                    Task { await store.removeFromPlaylist(editable.browseId, song: song) }
                }
            }
            SheetDivider(color: palette.dividerColor, vertical: 6)
        }

        SongDownloadRow(song: song, isOffline: isOffline, accent: palette.accentColor)
        SheetActionRow(symbol: AppSymbol.radio, label: L10n.startRadio, accent: palette.accentColor, identifier: "songActions.radio") {
            close()
            Task { await player.startRadio(from: song) }
        }
        SheetActionRow(symbol: AppSymbol.playNext, label: L10n.playNext, accent: palette.accentColor, identifier: "songActions.playNext") {
            close()
            player.playNext([song])
        }
        SheetActionRow(symbol: AppSymbol.addToQueue, label: L10n.addToQueue, accent: palette.accentColor, identifier: "songActions.addToQueue") {
            close()
            player.addToQueue([song])
        }
        if let albumId {
            SheetActionRow(symbol: AppSymbol.album, label: L10n.openAlbum, accent: palette.accentColor, identifier: "songActions.openAlbum") {
                // The track's cover stands in for the album's until the page loads its own.
                openPage(.album(browseId: albumId, seed: BrowseItem(browseId: albumId, title: song.albumName ?? song.title,
                                                                     subtitle: song.artist, thumbnailUrl: song.thumbnailUrl, type: .album)))
            }
        } else if resolvingLinks {
            loadingRow(symbol: AppSymbol.album, label: L10n.openAlbum, palette: palette)
        }
        if let artistId {
            SheetActionRow(symbol: "person", label: L10n.openArtist, accent: palette.accentColor, identifier: "songActions.openArtist") {
                // Never the track's cover for an artist: that page loads its own picture.
                openPage(.artist(browseId: artistId, seed: BrowseItem(browseId: artistId, title: song.artist, subtitle: L10n.artist,
                                                                       thumbnailUrl: nil, type: .artist)))
            }
        } else if resolvingLinks {
            loadingRow(symbol: "person", label: L10n.openArtist, palette: palette)
        }
        if !fromPlayer, !isOffline, !song.videoId.isEmpty {
            SheetActionRow(symbol: "hand.raised.slash", label: "Don't recommend this", accent: palette.accentColor,
                           identifier: "songActions.hide") {
                close()
                HiddenPicks.shared.hide(song.videoId)
                player.notice = QueueNotice(message: "Removed from your recommendations", symbol: "hand.raised.slash")
            }
        }
        if fromPlayer {
            SheetActionRow(symbol: AppSymbol.sleepTimer, label: L10n.sleepTimer, value: sleepTimerStatus,
                           accent: palette.accentColor, identifier: "songActions.sleepTimer") {
                pickingSleepTimer = true
            }
            // Local files use the same lyric clock, so this sits outside the online-only rows.
            SheetActionRow(symbol: "slider.horizontal.3", label: L10n.lyricsOffset, accent: palette.accentColor,
                           identifier: "songActions.lyricsOffset") {
                model.router.present(.lyricsOffset)
            }
            SheetActionRow(symbol: "paintpalette", label: "Player Appearance", accent: palette.accentColor,
                           identifier: "songActions.playerAppearance") {
                model.router.present(.playerAppearance)
            }
        }
        if !isOffline, !song.videoId.isEmpty, let url = DetailText.shareURL(videoId: song.videoId) {
            SheetActionRow(symbol: AppSymbol.share,
                           label: preparingShare ? "Preparing…" : L10n.share,
                           accent: palette.accentColor,
                           enabled: !preparingShare,
                           identifier: "songActions.share") {
                preparingShare = true
                Task {
                    let image = await SongShareCard.render(song: song)
                    sharePayload = SongSharePayload(image: image, url: url, title: song.title)
                    preparingShare = false
                }
            }
        }
        if fromPlayer {
            // Last, and only from the player: it is about the track playing now.
            SheetActionRow(symbol: "ladybug", label: L10n.copyLog, accent: palette.accentColor, identifier: "songActions.copyLog") {
                let text = TrackLog.shared.forTrack(song)
                UIPasteboard.general.string = text
                let lines = text.split(separator: "\n", omittingEmptySubsequences: false).count
                player.notice = QueueNotice(message: L10n.logCopiedLineCount(lines), symbol: nil)
                close()
            }
        }
    }

    /// From the player: stop (or bring back) the looping animated cover. The same switch as
    /// Settings → Animated cover art.
    @ViewBuilder
    private func canvasRow(palette: ArtworkPalette) -> some View {
        if fromPlayer {
            let on = settings.animatedCanvas
            SheetActionRow(symbol: on ? "stop.circle" : "play.square.stack",
                           label: on ? "Stop animated cover" : "Play animated cover", accent: palette.accentColor) {
                settings.animatedCanvas.toggle()
                close()
            }
            SheetDivider(color: palette.dividerColor, vertical: 6)
        }
    }

    /// The version rows: which recording is playing, answered before anything else on the menu.
    @ViewBuilder
    private func versionRows(palette: ArtworkPalette) -> some View {
        let quality = PlayerQualityMenu.row(
            for: song, openedFromPlayer: fromPlayer,
            currentItem: player.currentSong.map { PlayerQualityMenu.CurrentItem(mediaId: $0.videoId, playbackURI: nil) }
        )
        // Offered from the player outside a party (every member plays the same cut). Android showed
        // it only once the other cut was known to exist; the iOS player looks for it when asked and
        // says so if there is none.
        let offersVersion = fromPlayer && !player.isInParty && !isOffline
        if quality != nil || offersVersion {
            switch quality {
            case .revertToOriginal:
                SheetActionRow(symbol: "arrow.uturn.backward", label: L10n.revertToOriginal, accent: palette.accentColor) {
                    player.revertToOriginal()
                    close()
                }
            case .upgradeQuality(let enabled):
                SheetActionRow(symbol: "sparkles", label: L10n.upgradeQuality, accent: palette.accentColor, enabled: enabled) {
                    player.upgradeQuality()
                    close()
                }
            case nil:
                EmptyView()
            }
            // Only the way back to sound is offered: a video is opened as one, not converted to from a song.
            if offersVersion, player.showsPicture {
                let watching = player.showsPicture
                SheetActionRow(symbol: watching ? AppSymbol.musicNote : "video",
                               label: watching ? L10n.convertToAudio : L10n.convertToVideo, accent: palette.accentColor) {
                    close()
                    // A video already playing as sound only just gets its picture; a track whose own picture
                    // was being watched just goes back to its cover.
                    if !watching, song.isVideo {
                        player.showPicture()
                    } else if watching, !song.isVideo {
                        player.hidePicture()
                    } else {
                        Task { await player.switchVersion() }
                    }
                }
            }
            SheetDivider(color: palette.dividerColor, vertical: 6)
        }
    }

    private func loadingRow(symbol: String, label: String, palette: ArtworkPalette) -> some View {
        SheetActionRowLabel(symbol: symbol, label: label, enabled: false, trailing: AnyView(ProgressView().controlSize(.small)))
    }

    /// "Remove from this playlist": only on a playlist page the account can edit, for a row that
    /// carries the per-entry id a removal is expressed in, and never from the player.
    private var editablePlaylist: UserPlaylist? {
        guard !fromPlayer, song.setVideoId != nil else { return nil }
        guard let top = model.router.path(for: model.router.selectedTab).last, case .playlist(let browseId, _) = top else { return nil }
        return store.editablePlaylist(browseId)
    }

    private var sleepTimerStatus: String? {
        guard let timer = player.sleepTimer else { return nil }
        if timer.afterTrack { return L10n.afterThisSong }
        guard let remaining = player.sleepTimerRemaining else { return nil }
        let seconds = Int(remaining.rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// Only the player's copy of a track is ever missing its album and artist ids and backfills them
    /// — a row opened from a list already has whatever it will ever have.
    private func resolveLinksIfNeeded() async {
        guard fromPlayer, !isOffline, song.albumId == nil || song.artistId == nil else { return }
        resolvingLinks = true
        links = try? await model.repository.trackLinks(videoId: song.videoId)
        resolvingLinks = false
    }

    private func close() {
        model.router.dismissSheet()
        dismiss()
    }

    /// Navigating takes the player down with the sheet, or the page lands behind a still-covering
    /// player.
    private func openPage(_ route: AppRoute) {
        close()
        model.router.nowPlaying.close()
        model.router.open(route)
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

/// What the share sheet hands over: the story-sized picture and the playable link. Chat apps get
/// both. Snapchat, given both, sends only the link and drops the picture, so it gets the picture
/// alone and the link goes to the clipboard, ready for Snapchat's own link button.
struct SongSharePayload: Identifiable {
    let id = UUID()
    let image: UIImage
    let url: URL
    let title: String
}

private struct SongShareActivity: UIViewControllerRepresentable {
    let payload: SongSharePayload

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [payload.image, SongShareLink(url: payload.url)],
                                 applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// The link as a share item that steps aside for Snapchat.
final class SongShareLink: NSObject, UIActivityItemSource {
    let url: URL
    private let copy: (URL) -> Void

    init(url: URL, copy: @escaping (URL) -> Void = { UIPasteboard.general.url = $0 }) {
        self.url = url
        self.copy = copy
    }

    func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { url }

    func activityViewController(_ controller: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        // Snapchat's bundle identifiers start with its maker's old name, Toyopa.
        guard activityType?.rawValue.hasPrefix("com.toyopagroup.") == true else { return url }
        copy(url)
        return nil
    }
}

/// Draws a real image rather than asking the receiving app to invent a link preview. The 9:16
/// canvas fills a Story edge to edge: the cover's own colours behind, the cover and its names on top.
enum SongShareCard {
    static let size = CGSize(width: 1080, height: 1920)

    static func render(song: Song, loader: @escaping @Sendable (URL) async -> UIImage? = loadArtwork) async -> UIImage {
        let artwork: UIImage?
        if let raw = song.thumbnailUrl, let url = URL(string: raw) {
            artwork = await loader(url)
        } else {
            artwork = nil
        }
        return await Task.detached(priority: .userInitiated) {
            draw(song: song, artwork: artwork)
        }.value
    }

    @Sendable private static func loadArtwork(_ url: URL) async -> UIImage? {
        await ArtworkImageCache.shared.image(for: url, pixels: 1000)
    }

    static func draw(song: Song, artwork: UIImage?) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let colours = palette(artwork)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            drawBackdrop(colours, in: context.cgContext)

            let art = CGRect(x: 130, y: 390, width: 820, height: 820)
            let artPath = UIBezierPath(roundedRect: art, cornerRadius: 36)
            context.cgContext.saveGState()
            context.cgContext.setShadow(offset: CGSize(width: 0, height: 30), blur: 80,
                                        color: UIColor.black.withAlphaComponent(0.45).cgColor)
            colours[0].setFill()
            artPath.fill()
            context.cgContext.restoreGState()

            context.cgContext.saveGState()
            artPath.addClip()
            if let artwork {
                artwork.draw(in: aspectFillRect(image: artwork, bounds: art))
            }
            context.cgContext.restoreGState()

            drawText(song.title, in: CGRect(x: 130, y: 1270, width: 820, height: 76),
                     font: .systemFont(ofSize: 56, weight: .bold), color: .white, alignment: .center)
            drawText(song.artist, in: CGRect(x: 130, y: 1354, width: 820, height: 52),
                     font: .systemFont(ofSize: 38, weight: .medium),
                     color: UIColor.white.withAlphaComponent(0.75), alignment: .center)
            drawText("▶  VELORA", in: CGRect(x: 130, y: 1500, width: 820, height: 56),
                     font: .systemFont(ofSize: 38, weight: .heavy), color: .white, alignment: .center)
        }
    }

    /// Four colours from the four quarters of the cover, pushed to be rich enough to read as colour
    /// and dark enough to carry white text.
    static func palette(_ artwork: UIImage?) -> [UIColor] {
        let fallback = [(0.75, 0.55, 0.38), (0.83, 0.65, 0.45), (0.68, 0.60, 0.30), (0.90, 0.50, 0.35)]
            .map { UIColor(hue: $0.0, saturation: $0.1, brightness: $0.2, alpha: 1) }
        guard let cg = artwork?.cgImage else { return fallback }
        var pixels = [UInt8](repeating: 0, count: 16)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: 2, height: 2, bitsPerComponent: 8,
                                          bytesPerRow: 8, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(cg, in: CGRect(x: 0, y: 0, width: 2, height: 2))
            return true
        }
        guard drawn else { return fallback }
        return (0..<4).map { index in
            let colour = UIColor(red: CGFloat(pixels[index * 4]) / 255, green: CGFloat(pixels[index * 4 + 1]) / 255,
                                 blue: CGFloat(pixels[index * 4 + 2]) / 255, alpha: 1)
            var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
            colour.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
            // A grey cover stays grey: saturating near-grey would invent a colour.
            return UIColor(hue: hue, saturation: saturation < 0.12 ? saturation : min(1, saturation * 1.35),
                           brightness: min(0.68, max(0.24, brightness)), alpha: 1)
        }
    }

    /// Soft pools of those colours over one another, edge to edge.
    private static func drawBackdrop(_ colours: [UIColor], in context: CGContext) {
        colours[2].setFill()
        context.fill(CGRect(origin: .zero, size: size))
        let pools: [(UIColor, CGPoint)] = [
            (colours[0], CGPoint(x: 0, y: 150)), (colours[1], CGPoint(x: size.width, y: 560)),
            (colours[3], CGPoint(x: 90, y: 1500)), (colours[0], CGPoint(x: size.width, y: size.height))
        ]
        for (colour, centre) in pools {
            let fade = [colour.cgColor, colour.withAlphaComponent(0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: fade, locations: [0, 1])
            else { continue }
            context.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                       endCenter: centre, endRadius: 1150, options: [])
        }
    }

    private static func aspectFillRect(image: UIImage, bounds: CGRect) -> CGRect {
        guard image.size.width > 0, image.size.height > 0 else { return bounds }
        let scale = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let fitted = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return CGRect(x: bounds.midX - fitted.width / 2, y: bounds.midY - fitted.height / 2,
                      width: fitted.width, height: fitted.height)
    }

    private static func drawText(_ text: String, in rect: CGRect, font: UIFont, color: UIColor,
                                 alignment: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byTruncatingTail
        (text as NSString).draw(in: rect, withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    }
}

/// One row carrying the whole life of a download (SongActionsSheet.kt's DownloadRow): start it,
/// watch it, cancel it, delete what it produced. A failure stays legible as a failure whatever the
/// sleeve is tinted.
struct SongDownloadRow: View {
    let song: Song
    let isOffline: Bool
    let accent: Color

    @Environment(AppModel.self) private var model

    var body: some View {
        let store = CollectionsStore.shared(for: model)
        let service = store.service
        switch service.downloadState(song.videoId) {
        case .queued:
            // Held for Wi-Fi says why it sits still; a plain "Queued" on a stuck row reads as
            // broken (Android says it in the tap's toast; the row carries it here).
            SheetActionRow(symbol: "arrow.down.circle.dotted",
                           label: DownloadNotice.queuedRowLabel(waitingForWiFi: service.isWaitingForWiFi),
                           value: L10n.cancel, accent: accent,
                           identifier: "songActions.download") {
                service.cancelDownload(song.videoId)
            }
        case .running(let fraction):
            // Indeterminate until the first response names a length: a stuck "0%" reads as broken.
            SheetActionRow(symbol: "arrow.down.circle.dotted", label: L10n.downloadNotificationTitle,
                           value: fraction > 0 ? "\(Int(fraction * 100))%" : nil, tint: accent, accent: accent,
                           identifier: "songActions.download") {
                service.cancelDownload(song.videoId)
            }
        case .failed(let reason):
            SheetActionRow(symbol: "exclamationmark.circle", label: reason, value: L10n.retry, tint: .red, accent: .red,
                           identifier: "songActions.download") {
                store.download(song)
            }
        case nil:
            if service.isDownloaded(song.videoId) {
                SheetActionRow(symbol: AppSymbol.downloaded, label: L10n.savedToDownloads, value: L10n.delete, tint: accent, accent: accent,
                               identifier: "songActions.download") {
                    service.deleteDownload(song.videoId)
                }
            } else if !isOffline {
                SheetActionRow(symbol: AppSymbol.download, label: L10n.download, accent: accent, identifier: "songActions.download") {
                    // Stays open: the row it turns into is the progress.
                    store.download(song)
                }
            }
        }
    }
}

/// End of track or a duration, and a way out once one is running (SongActionsSheet.kt's
/// SleepTimerPicker). "After this song" leads: it is the one people reach for at the end of a listen.
struct SleepTimerPicker: View {
    let accent: Color
    let divider: Color
    let onBack: () -> Void

    @Environment(PlayerController.self) private var player

    var body: some View {
        let timer = player.sleepTimer
        VStack(spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                SheetPanelHeader(title: L10n.sleepTimer, subtitle: subtitle(timer), onBack: onBack)
            }
            SheetDivider(color: divider)
            option(L10n.afterThisSong, selected: timer?.afterTrack == true) {
                player.startSleepTimerAfterTrack()
            }
            ForEach(SleepTimerRequest.presetMinutes, id: \.self) { minutes in
                presetOption(minutes, timer: timer)
            }
            if timer != nil {
                SheetActionRow(symbol: AppSymbol.close, label: L10n.turnOffTimer, accent: accent, identifier: "sleepTimer.off") {
                    player.cancelSleepTimer()
                    onBack()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sheet.sleepTimer")
    }

    private func subtitle(_ timer: SleepTimerState?) -> String {
        if let remaining = player.sleepTimerRemaining {
            let seconds = Int(remaining.rounded(.up))
            return L10n.pauseCountdown(String(format: "%d:%02d", seconds / 60, seconds % 60))
        }
        return timer?.afterTrack == true ? L10n.pauseAfterSong : L10n.pauseAfterAWhile
    }

    private func presetOption(_ minutes: Int, timer: SleepTimerState?) -> some View {
        let label: String = minutes == 60 ? L10n.oneHour : L10n.minuteCount(minutes)
        let selected: Bool = timer?.presetMinutes == minutes && timer?.afterTrack != true
        return option(label, selected: selected) { player.startSleepTimer(minutes: minutes) }
    }

    private func option(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.shared.play(.select)
            action()
            onBack()
        } label: {
            HStack {
                Text(label).font(CollectionsType.body)
                Spacer()
                if selected {
                    Image(systemName: AppSymbol.check)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accent)
                        .accessibilityLabel(L10n.running)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }
        .buttonStyle(SheetRowButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
