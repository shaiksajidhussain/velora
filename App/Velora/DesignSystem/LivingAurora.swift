import SwiftUI

/// Aurora: soft light fields in a set of colours (usually the artwork's or the theme's), held still.
///
/// Phase 3 drifted these on a 30 fps clock; Phase 4 keeps the colours and drops the motion, so a
/// screen with an aurora costs nothing while it sits idle. It is one mesh gradient, drawn once.
struct LivingAurora: View {
    var colors: [Color]
    var base: Color = .black

    var body: some View {
        field.accessibilityHidden(true)
    }

    private var palette: [Color] {
        let c = colors.isEmpty ? [.purple, .blue, .pink] : colors
        return (0..<4).map { c[$0 % c.count] }
    }

    @ViewBuilder
    private var field: some View {
        let p = palette
        if #available(iOS 18.0, *) {
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.62], [0.66, 0.57], [1, 0.54],
                    [0, 1], [0.38, 1], [1, 1],
                ],
                colors: [
                    base, p[0].opacity(0.85), base,
                    p[1].opacity(0.7), p[2].opacity(0.9), p[3].opacity(0.6),
                    base, p[0].opacity(0.55), base,
                ]
            )
        } else {
            ZStack {
                base
                RadialGradient(colors: [p[0].opacity(0.7), .clear], center: UnitPoint(x: 0.5, y: 0.55), startRadius: 0, endRadius: 360)
                RadialGradient(colors: [p[1].opacity(0.7), .clear], center: UnitPoint(x: 0.8, y: 0.2), startRadius: 0, endRadius: 360)
                RadialGradient(colors: [p[2].opacity(0.7), .clear], center: UnitPoint(x: 0.2, y: 0.4), startRadius: 0, endRadius: 360)
            }
        }
    }
}
