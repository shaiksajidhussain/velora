import AppIntents
import SwiftUI
import WidgetKit

/// The Lock Screen cat: VELORA's own little DJ. It plays while the music does, sleeps when it is
/// paused, and changes instrument when tapped. Widgets can't run free animations, so its paws move
/// on each redraw: a tap, a play or pause, a new song.
enum LockCat {
    enum Trick: Int, CaseIterable { case decks, drums, keys }

    static let tapsKey = "lock_cat_taps"
    static var taps: Int { NowPlayingSnapshot.sharedDefaults?.integer(forKey: tapsKey) ?? 0 }

    static func trick(taps: Int) -> Trick { Trick.allCases[abs(taps) % Trick.allCases.count] }

    /// Which paw is up. Changes with a tap and with the song.
    static func leftPawUp(taps: Int, videoId: String) -> Bool {
        (taps + videoId.unicodeScalars.reduce(0) { $0 + Int($1.value) }) % 2 == 0
    }
}

/// A tap on the cat: the next instrument.
struct PetCatIntent: AppIntent {
    static var title: LocalizedStringResource = "Pet the cat"
    static var isDiscoverable = false
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        NowPlayingSnapshot.sharedDefaults?.set(LockCat.taps + 1, forKey: LockCat.tapsKey)
        return .result()
    }
}

/// The cat's head, drawn in a 100-point square. White, with the face cut out of it, so the Lock
/// Screen's one-colour rendering keeps it readable.
struct CatHead: View {
    var awake: Bool

    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height) / 100
            context.translateBy(x: (size.width - 100 * s) / 2, y: (size.height - 100 * s) / 2)
            context.scaleBy(x: s, y: s)

            var head = Path(ellipseIn: CGRect(x: 14, y: 26, width: 72, height: 62))
            for ear in [[CGPoint(x: 17, y: 50), CGPoint(x: 18, y: 8), CGPoint(x: 46, y: 30)],
                        [CGPoint(x: 54, y: 30), CGPoint(x: 82, y: 8), CGPoint(x: 83, y: 50)]] {
                head.move(to: ear[0]); head.addLine(to: ear[1]); head.addLine(to: ear[2]); head.closeSubpath()
            }
            context.fill(head, with: .color(.white))

            context.blendMode = .destinationOut
            let line = StrokeStyle(lineWidth: 5, lineCap: .round)
            var face = Path()
            for x in [35.0, 65.0] {
                face.move(to: CGPoint(x: x - 8, y: 55))
                // Happy arches while it plays, closed lids while it sleeps.
                face.addQuadCurve(to: CGPoint(x: x + 8, y: 55), control: CGPoint(x: x, y: awake ? 42 : 62))
            }
            face.move(to: CGPoint(x: 42, y: 70))
            face.addQuadCurve(to: CGPoint(x: 50, y: 69), control: CGPoint(x: 46, y: 76))
            face.addQuadCurve(to: CGPoint(x: 58, y: 70), control: CGPoint(x: 54, y: 76))
            context.stroke(face, with: .color(.black), style: line)
            context.fill(Path(ellipseIn: CGRect(x: 46, y: 62, width: 8, height: 6)), with: .color(.black))

            context.blendMode = .normal
            if awake {
                // Headphones.
                var band = Path()
                band.addArc(center: CGPoint(x: 50, y: 52), radius: 41, startAngle: .degrees(200),
                            endAngle: .degrees(340), clockwise: false)
                context.stroke(band, with: .color(.white), style: line)
                for x in [5.0, 82.0] {
                    context.fill(Path(roundedRect: CGRect(x: x, y: 44, width: 13, height: 26), cornerRadius: 6),
                                 with: .color(.white))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The cat at its instrument.
struct CatAtPlay: View {
    var playing: Bool
    var trick: LockCat.Trick
    var leftPawUp: Bool

    var body: some View {
        ZStack {
            CatHead(awake: playing).frame(width: 38, height: 38).offset(y: -9)
            instrument.offset(y: 17)
            paw(up: playing && leftPawUp).offset(x: -13)
            paw(up: playing && !leftPawUp).offset(x: 13)
            if playing {
                Image(systemName: "music.note").font(.system(size: 9, weight: .bold))
                    .offset(x: leftPawUp ? 24 : -24, y: -18)
            } else {
                Text("z z").font(.system(size: 9, weight: .heavy, design: .rounded)).offset(x: 21, y: -20)
            }
        }
        .frame(width: 56, height: 56)
    }

    private func paw(up: Bool) -> some View {
        Capsule().frame(width: 9, height: 8).offset(y: up ? 7 : 12)
    }

    @ViewBuilder
    private var instrument: some View {
        switch trick {
        case .decks:
            HStack(spacing: 4) {
                ForEach(0..<2, id: \.self) { _ in
                    Circle().strokeBorder(lineWidth: 2.5).overlay(Circle().frame(width: 4, height: 4))
                        .frame(width: 21, height: 21)
                }
            }
        case .drums:
            HStack(spacing: 4) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 4).strokeBorder(lineWidth: 2.5).frame(width: 21, height: 17)
                        .overlay(alignment: .top) { Capsule().frame(width: 21, height: 4) }
                }
            }
        case .keys:
            HStack(spacing: 1.5) {
                ForEach(0..<7, id: \.self) { _ in RoundedRectangle(cornerRadius: 1.5).frame(width: 5, height: 14) }
            }
        }
    }
}

/// Rectangular: tap the cat for a new instrument, or use the buttons beside it.
struct LockCatView: View {
    var snapshot: NowPlayingSnapshot?
    var taps: Int

    var body: some View {
        let face = WidgetFace(snapshot)
        HStack(spacing: 6) {
            Button(intent: PetCatIntent()) {
                CatAtPlay(playing: face.isPlaying, trick: LockCat.trick(taps: taps),
                          leftPawUp: LockCat.leftPawUp(taps: taps, videoId: snapshot?.videoId ?? ""))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pet the cat")
            VStack(alignment: .leading, spacing: 2) {
                Text(face.title).font(.system(size: 13, weight: .semibold)).lineLimit(2).widgetAccentable()
                if face.hasTrack {
                    HStack(spacing: 0) {
                        key(TogglePlaybackIntent(), face.toggleSymbol, face.toggleLabel, 1)
                        key(NextTrackIntent(), "forward.fill", SharedStrings.widgetNext, face.opacity(.next))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func key<Intent: AppIntent>(_ intent: Intent, _ symbol: String, _ label: String, _ opacity: Double) -> some View {
        Button(intent: intent) {
            Image(systemName: symbol).font(.system(size: 16, weight: .bold)).opacity(opacity)
                .frame(maxWidth: .infinity, minHeight: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Circular: the cat itself is the play button. Awake with headphones while playing, asleep if not.
struct LockCatButtonView: View {
    var snapshot: NowPlayingSnapshot?

    var body: some View {
        let face = WidgetFace(snapshot)
        let icon = ZStack {
            AccessoryWidgetBackground()
            CatHead(awake: face.isPlaying).padding(6)
        }
        if face.hasTrack {
            Button(intent: TogglePlaybackIntent()) { icon }.buttonStyle(.plain).accessibilityLabel(face.toggleLabel)
        } else {
            icon.accessibilityLabel(face.toggleLabel)
        }
    }
}

/// Circular: skip, or like the song.
struct LockActionView: View {
    enum Action { case next, like }

    var action: Action
    var snapshot: NowPlayingSnapshot?

    var body: some View {
        let face = WidgetFace(snapshot)
        let symbol = action == .next ? "forward.fill" : face.likeSymbol
        let label = action == .next ? SharedStrings.widgetNext : face.likeLabel
        let icon = ZStack {
            AccessoryWidgetBackground()
            Image(systemName: symbol).font(.system(size: 21, weight: .bold))
        }
        if !face.hasTrack {
            icon.accessibilityLabel(label)
        } else if action == .next {
            Button(intent: NextTrackIntent()) { icon }.buttonStyle(.plain).accessibilityLabel(label)
        } else {
            Button(intent: ToggleLikeIntent()) { icon }.buttonStyle(.plain).accessibilityLabel(label)
        }
    }
}
