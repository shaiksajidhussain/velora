import SwiftUI

/// Living Aurora: slowly drifting light fields in a set of colours (usually the artwork's).
///
/// Generated motion, not audio analysis. It follows the Motion setting (and Reduce Motion, which
/// arrives here as `.off`), pauses when the scene is not active and draws a still frame then.
struct LivingAurora: View {
    var colors: [Color]
    var base: Color = .black
    /// 0…1.5: how far and fast the fields drift.
    var energy: Double = 1

    @Environment(\.effectiveMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase
    private var power: PowerState { .shared }

    var body: some View {
        // Still while the scene is inactive or hidden, under Reduce Motion / Motion off, and in Low Power Mode.
        let animate = motion != .off && scenePhase == .active && !power.lowPower
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animate)) { context in
            let t = animate ? context.date.timeIntervalSinceReferenceDate * 0.12 * energy * max(motion.amount, 0.3) : 0
            field(t)
        }
        .accessibilityHidden(true)
    }

    private var palette: [Color] {
        let c = colors.isEmpty ? [.purple, .blue, .pink] : colors
        return (0..<4).map { c[$0 % c.count] }
    }

    @ViewBuilder
    private func field(_ t: Double) -> some View {
        if #available(iOS 18.0, *) {
            let p = palette
            let wobble = { (phase: Double, amount: Double) -> Float in Float(0.5 + sin(t + phase) * amount) }
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [wobble(0.0, 0.18), 0], [1, 0],
                    [0, wobble(1.3, 0.16)], [wobble(2.1, 0.2), wobble(0.7, 0.2)], [1, wobble(2.9, 0.16)],
                    [0, 1], [wobble(3.7, 0.18), 1], [1, 1],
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
                ForEach(0..<3, id: \.self) { i in
                    let phase = Double(i) * 2.1
                    RadialGradient(colors: [palette[i].opacity(0.7), .clear], center: UnitPoint(x: 0.5 + sin(t + phase) * 0.3, y: 0.3 + cos(t + phase) * 0.25),
                                   startRadius: 0, endRadius: 360)
                }
            }
        }
    }
}

/// A label for generated motion, so it is never mistaken for an official video or analysis.
struct GeneratedMotionBadge: View {
    var body: some View { SourceBadge(label: "Generated motion") }
}
