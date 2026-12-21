import SwiftUI
import UIKit

// Ports AppIcon.kt and the "App icon" row of ui/screens/SettingsSheet.kt (Advanced group).
//
// iOS swaps alternate icons with `setAlternateIconName`. Every choice is the VELORA logo in a
// different finish, one app icon set each in the asset catalog, listed in the
// ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES build setting. The home screen's own Dark, Clear
// and Tinted styles apply on top of whichever icon is chosen.

/// The home-screen icon choices. The raw value is the icon set's name.
enum AppIconChoice: String, CaseIterable, Identifiable {
    /// VELORA's icon, the primary one.
    case `default` = "VeloraIcon"
    case monochrome = "VeloraMonochrome"
    case liquidGlass = "VeloraLiquidGlass"
    case oled = "VeloraOLED"
    case light = "VeloraLight"
    case aurora = "VeloraAurora"
    case gradient = "VeloraGradient"

    var id: Self { self }

    /// What `setAlternateIconName` takes: nil puts the primary icon back.
    var alternateName: String? { self == .default ? nil : rawValue }

    /// The tile image in the asset catalog: an app icon can't be loaded as an image at run time.
    var preview: String { rawValue + "Preview" }

    var label: String {
        switch self {
        case .default: "Original"
        case .monochrome: "Monochrome"
        case .liquidGlass: "Liquid Glass"
        case .oled: "OLED Black"
        case .light: "Light"
        case .aurora: "Aurora"
        case .gradient: "Gradient"
        }
    }

    /// The choice for the icon the system shows. A name this build doesn't know, from a build
    /// that had another icon, reads as the default, which is also what the system falls back to.
    init(alternateName: String?) {
        self = alternateName.flatMap(Self.init(rawValue:)) ?? .default
    }
}

/// The "App icon" row: its title, and under it a sideways strip of tiles with the chosen one's
/// name in bold and the accent colour (Android's 68 dp tile with its label under it).
struct AppIconPickerRow: View {
    @State private var selected = AppIconChoice(alternateName: UIApplication.shared.alternateIconName)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsRow(symbol: "square.grid.2x2", title: L10n.appIcon)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(AppIconChoice.allCases) { tile($0) }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.bottom, 6)
    }

    private func tile(_ choice: AppIconChoice) -> some View {
        let isSelected = choice == selected
        return Button {
            choose(choice)
        } label: {
            VStack(spacing: 6) {
                Image(choice.preview)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: isSelected ? 2.5 : 0.5)
                    }
                Text(choice.label)
                    .font(.inter(12, .regular, relativeTo: .caption))
                    .fontWeight(isSelected ? .bold : .regular)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 84)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(choice.label)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// Marks the tile at once, as Android does, then the system confirms the change with its own
    /// alert. Whatever comes back, and in whatever order quick taps come back, the tile marked
    /// afterwards is the icon the system now shows.
    private func choose(_ choice: AppIconChoice) {
        guard choice != selected else { return }
        selected = choice
        Task {
            try? await UIApplication.shared.setAlternateIconName(choice.alternateName)
            selected = AppIconChoice(alternateName: UIApplication.shared.alternateIconName)
        }
    }
}
