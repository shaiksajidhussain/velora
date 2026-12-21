import SwiftUI

/// VELORA's identity. VELORA is a redesign of BitChord (GPL-3.0); the upstream credit is kept
/// wherever the app names itself (Settings colophon, About) and in the repository's notices.
enum Brand {
    static let name = "VELORA"
    static let tagline = "Feel every sound."
    static let upstreamCredit = "Based on BitChord by Kushagra Singh · GPL-3.0"
    static let upstreamURL = URL(string: "https://github.com/kushagrasinghx/BitChord")!
}

/// The VELORA wordmark: tracked capitals, as in the original app.
struct Wordmark: View {
    var size: CGFloat = 15

    var body: some View {
        Text(Brand.name)
            .scaledFont(size, weight: .semibold)
            .tracking(size * 0.55)
            .accessibilityLabel(Brand.name)
    }
}

/// The app icon artwork, as an image (the icon itself cannot be loaded at run time).
struct VeloraLogo: View {
    var size: CGFloat = 64

    var body: some View {
        Image("VeloraLogo")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: size * 0.12, y: size * 0.06)
            .accessibilityHidden(true)
    }
}

/// Logo, wordmark and tagline, for the top of Settings and the appearance hub.
struct BrandHeader: View {
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            VeloraLogo(size: 72)
            Wordmark(size: 20)
            Text(Brand.tagline)
                .font(.inter(15, .regular, relativeTo: .subheadline))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background {
            RadialGradient(colors: [theme.accentColor.opacity(0.25), .clear], center: .top, startRadius: 0, endRadius: 220)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Brand.name). \(Brand.tagline)")
    }
}
