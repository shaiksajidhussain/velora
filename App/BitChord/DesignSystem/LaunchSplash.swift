import SwiftUI

/// VELORA's launch: the eclipse mark from the original logo drawn natively — the glow rises, the
/// ring draws itself, a line of light sweeps across, then the wordmark and "Feel every sound." —
/// and it lifts away over Home in about a second.
///
/// It never holds the app back: the app is built and loading underneath from the first frame, and
/// the overlay takes no touches. It plays once per process (not on return from the background), on
/// the same colour as the system launch screen (`LaunchBackground`), so there is no flash. Reduce
/// Motion shows the finished mark and fades it. Plain shapes and gradients only: no shaders.
struct LaunchSplash: View {
    @MainActor private static var played = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = !LaunchSplash.played && !LaunchSplash.uiTesting
    @State private var glow = false
    @State private var ring: CGFloat = 0
    @State private var sweep = false
    @State private var wordmark = false
    @State private var tagline = false
    @State private var leaving = false

    private static let background = Color("LaunchBackground")

    /// UI tests measure the first frames of the app itself; the mark would sit over them.
    private static var uiTesting: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-uitesting")
        #else
        false
        #endif
    }
    private static let violet = Color(red: 0.84, green: 0.45, blue: 0.93)
    private static let magenta = Color(red: 0.75, green: 0.25, blue: 0.62)

    var body: some View {
        if visible {
            ZStack {
                Self.background
                VStack(spacing: 22) {
                    mark.frame(width: 132, height: 132)
                    VStack(spacing: 8) {
                        Wordmark(size: 20)
                            .foregroundStyle(.white)
                            .opacity(wordmark ? 1 : 0)
                            .offset(y: wordmark ? 0 : 6)
                        Text(Brand.tagline)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.6))
                            .opacity(tagline ? 1 : 0)
                    }
                }
                .scaleEffect(leaving ? 1.04 : 1)
            }
            .ignoresSafeArea()
            .opacity(leaving ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task { await play() }
        }
    }

    /// The eclipse: a glow, a dark disc in a thin bright ring, and the horizon line through it.
    private var mark: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Self.violet.opacity(0.75), Self.magenta.opacity(0.35), .clear],
                                     center: .center, startRadius: 30, endRadius: 96))
                .frame(width: 220, height: 220)
                .blur(radius: 14)
                .scaleEffect(glow ? 1 : 0.6)
                .opacity(glow ? 1 : 0)
            Capsule()
                .fill(LinearGradient(colors: [.clear, .white.opacity(0.9), .white.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(width: 230, height: 1.6)
                .scaleEffect(x: sweep ? 1 : 0.02)
                .opacity(sweep ? 1 : 0)
            Circle().fill(Self.background).frame(width: 76, height: 76)
            Circle()
                .trim(from: 0, to: ring)
                .stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .frame(width: 78, height: 78)
                .rotationEffect(.degrees(-90))
                .shadow(color: Self.violet, radius: 6)
        }
    }

    private func play() async {
        Self.played = true
        if reduceMotion {
            glow = true; ring = 1; sweep = true; wordmark = true; tagline = true
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.25)) { leaving = true }
            try? await Task.sleep(for: .milliseconds(260))
            visible = false
            return
        }
        withAnimation(.easeOut(duration: 0.5)) { glow = true }
        withAnimation(.easeInOut(duration: 0.45)) { ring = 1 }
        withAnimation(.easeOut(duration: 0.35).delay(0.28)) { sweep = true }
        withAnimation(.easeOut(duration: 0.3).delay(0.42)) { wordmark = true }
        withAnimation(.easeOut(duration: 0.3).delay(0.58)) { tagline = true }
        try? await Task.sleep(for: .milliseconds(920))
        withAnimation(.easeIn(duration: 0.26)) { leaving = true }
        try? await Task.sleep(for: .milliseconds(280))
        visible = false
    }
}
