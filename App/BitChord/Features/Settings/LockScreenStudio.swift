import Playback
import SwiftUI

// Lock Screen Studio: pick the look of the cover the system shows while music plays. The previews
// are the real composer's output (on the playing cover, or a sample one), framed in a mock lock
// screen. The frame is ours; the real screen's layout, crop, blur and controls are iOS's.

/// The playing track's decoded cover, or a drawn sample when nothing has loaded.
@MainActor
enum LockScreenPreviewCover {
    static func current(_ player: PlayerController?) -> CGImage {
        player?.engine.nowPlayingStillImage ?? sample
    }

    /// A sample cover: diagonal colour bands and a sun. Drawn once.
    static let sample: CGImage = {
        let side = 600
        let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        let s = CGFloat(side)
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [CGColor(srgbRed: 0.98, green: 0.42, blue: 0.32, alpha: 1),
                                           CGColor(srgbRed: 0.42, green: 0.16, blue: 0.62, alpha: 1),
                                           CGColor(srgbRed: 0.06, green: 0.1, blue: 0.3, alpha: 1)] as CFArray,
                                  locations: [0, 0.55, 1])!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
        ctx.setFillColor(CGColor(srgbRed: 1, green: 0.86, blue: 0.5, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: s * 0.3, y: s * 0.42, width: s * 0.4, height: s * 0.4))
        ctx.setFillColor(CGColor(srgbRed: 0.05, green: 0.06, blue: 0.16, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: s, height: s * 0.38))
        return ctx.makeImage()!
    }()
}

/// One look, composed for real at preview size, in a lock-screen frame.
struct LockScreenStylePreview: View {
    let style: LockScreenStyle
    let cover: CGImage
    var compact = false
    @State private var composed: CGImage?

    var body: some View {
        Group {
            if style == .fullScreen { fullScreen } else { card }
        }
        .task(id: style) {
            guard style != .originalArtwork else { composed = nil; return }
            let side = compact ? 360 : 900
            let source = cover
            let look = style
            composed = await Task.detached(priority: .userInitiated) {
                LockScreenArtworkComposer.compose(source, style: look, side: side)
            }.value
        }
    }

    /// iOS's full-screen lock-screen artwork: the picture from the top edge, the clock and the
    /// controls over it.
    private var fullScreen: some View {
        VStack(spacing: compact ? 4 : 8) {
            Text("9:41").font(.system(size: compact ? 22 : 54, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.25), radius: 6)
                .padding(.top, compact ? 8 : 22)
            Spacer(minLength: 0)
            if !compact { controls }
            Spacer(minLength: compact ? 6 : 18).frame(maxHeight: compact ? 6 : 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .top) {
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    // Below the square, the system continues the picture's own blurred foot.
                    Image(decorative: composed ?? cover, scale: 1)
                        .resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: compact ? 16 : 34).saturation(1.1)
                        .clipped()
                    Image(decorative: composed ?? cover, scale: 1)
                        .resizable().scaledToFit()
                        .frame(width: geo.size.width)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                }
            }
        }
        .clipped()
    }

    private var controls: some View {
        VStack(spacing: 0) {
            Capsule().fill(.white.opacity(0.35)).frame(height: 4).padding(.horizontal, 34).padding(.top, 10)
            HStack(spacing: 46) {
                Image(systemName: "backward.fill"); Image(systemName: "pause.fill").font(.title); Image(systemName: "forward.fill")
            }
            .foregroundStyle(.white).padding(.vertical, 12)
        }
    }

    private var card: some View {
        VStack(spacing: compact ? 4 : 8) {
                Text("9:41").font(.system(size: compact ? 22 : 54, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.top, compact ? 8 : 22)
                Spacer(minLength: 0)
                Image(decorative: composed ?? cover, scale: 1)
                    .resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: compact ? 6 : 14, style: .continuous))
                    .padding(.horizontal, compact ? 14 : 34)
                if !compact { controls }
                Spacer(minLength: compact ? 6 : 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // The system draws its own blurred wash behind the cover; a stand-in for it. A
            // background, so the filled picture never widens the layout.
            Image(decorative: composed ?? cover, scale: 1)
                .resizable().scaledToFill()
                .blur(radius: compact ? 14 : 30).saturation(1.2)
                .overlay(Color.black.opacity(0.35))
        }
        .clipped()
    }
}

struct LockScreenStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(PlayerController.self) private var player: PlayerController?
    @Environment(\.appearanceTheme) private var theme

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let cover = LockScreenPreviewCover.current(player)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LockScreenStylePreview(style: appearance.lockScreen.style, cover: cover)
                    .frame(height: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .padding(.horizontal, 48)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Preview of \(appearance.lockScreen.style.title) on the lock screen")
                    .accessibilityIdentifier("lockScreen.preview")
                Text(appearance.lockScreen.style.summary).font(.footnote).foregroundStyle(.secondary)
                    .padding(.horizontal, Space.inset)

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(LockScreenStyle.allCases) { style in
                        let selected = appearance.lockScreen.style == style
                        Button {
                            appearance.lockScreen.style = style
                        } label: {
                            VStack(spacing: 6) {
                                LockScreenStylePreview(style: style, cover: cover, compact: true)
                                    .frame(height: 170)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(selected ? theme.accentColor : .clear, lineWidth: 2.5)
                                    }
                                Text(style.title).font(.caption.weight(selected ? .semibold : .regular))
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(style.title)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("lockScreen.style.\(style.rawValue)")
                    }
                }
                .padding(.horizontal, Space.inset)

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Animated covers", isOn: $appearance.lockScreen.animated)
                        .accessibilityIdentifier("lockScreen.animated")
                    Text("On iOS 26 and later, a track's Canvas clip can play on the lock screen as a square or 3:4 cover, where the phone supports it. It replaces the look while it plays; the still stays as the fallback. Held back in Low Power Mode and with Reduce Motion.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Space.inset)

                VStack(alignment: .leading, spacing: 6) {
                    Label("What iOS decides", systemImage: "info.circle").font(.footnote.weight(.semibold))
                    Text("The lock screen is drawn by iOS. VELORA supplies the cover picture; the system chooses its size and crop, the blur behind it, the clock and the controls, and may show it small. The look is composed once per track and kept, and Low Power Mode shows the plain cover. Full screen is iOS's own mode for a large cover: tap the artwork on the lock screen to switch between it and the small one.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.horizontal, Space.inset)

                Button("Reset Lock Screen") { appearance.resetLockScreen() }
                    .font(.footnote)
                    .padding(.horizontal, Space.inset)
            }
            .padding(.vertical, 12)
        }
        .navigationTitle("Lock Screen Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.lockScreenStudio")
    }
}
