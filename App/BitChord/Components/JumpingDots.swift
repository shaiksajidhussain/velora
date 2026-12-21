import SwiftUI

/// Three dots that jump one after the other: the loading mark, as in Mochy. Holds still with Reduce
/// Motion, and while the app is not active.
struct JumpingDots: View {
    var size: CGFloat = 10
    var tint: Color = .white

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    private static let period = 0.9

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion || scenePhase != .active)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: size * 0.8) {
                ForEach(0..<3, id: \.self) { index in
                    // Each dot starts a third of a beat after the one before; the jump is the top half
                    // of a sine, so it rises, falls and rests before the next beat.
                    let phase = (time / Self.period - Double(index) * 0.18).truncatingRemainder(dividingBy: 1)
                    let lift = reduceMotion ? 0 : max(0, sin(phase * 2 * .pi)) * size * 1.1
                    Circle()
                        .fill(tint)
                        .frame(width: size, height: size)
                        .offset(y: -lift)
                }
            }
            .frame(height: size * 2.4, alignment: .bottom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
