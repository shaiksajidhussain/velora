import SwiftUI

/// `REPLAY'26 ▶`, beside the wordmark on Home (ports ReplayYearButton.kt).
///
/// Each letter rolls into the pill on its own, odd ones from above and even ones from below.
/// Every five seconds they carry on out the other side and roll back in; in between it sits still.
struct ReplayYearPill: View {
    let year: Int
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// -1 waiting to roll in, 0 in place, 1 rolled out.
    @State private var phase: CGFloat = -1

    private let height: CGFloat = 22

    /// The year on offer: this one, through December only.
    static func year(on date: Date, calendar: Calendar = .current) -> Int? {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return parts.month == 12 ? parts.year : nil
    }

    var body: some View {
        let glyphs = Array("REPLAY'" + String(format: "%02d", year % 100))
        let terminal = TerminalKit.home
        let shape = terminal == nil ? AnyShape(Capsule()) : AnyShape(Rectangle())
        return Button(action: action) {
            HStack(spacing: 0) {
                ForEach(Array(glyphs.enumerated()), id: \.offset) { index, glyph in
                    // Where this letter comes from: above (-1) or below (1). It leaves the other way.
                    let side: CGFloat = index.isMultiple(of: 2) ? -1 : 1
                    Text(String(glyph))
                        .offset(y: reduceMotion ? 0 : -side * phase * height)
                        .animation(.spring(response: 0.38, dampingFraction: 0.65).delay(Double(index) * 0.045), value: phase)
                }
                Image(systemName: "play.fill")
                    .font(.system(size: 8, weight: .bold))
                    .padding(.leading, 3)
            }
            .font(.system(size: 11, weight: .black, design: terminal == nil ? .default : .monospaced))
            .foregroundStyle(terminal?.screen ?? .white)
            .padding(.leading, 9)
            .padding(.trailing, 7)
            .frame(height: height)
            .background(terminal?.accent ?? Color(red: 0.34, green: 0.19, blue: 0.64))
            .clipShape(shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Replay \(String(year))")
        .accessibilityIdentifier("home.replayYear")
        .task(id: reduceMotion) { await roll() }
    }

    private func roll() async {
        if reduceMotion {
            phase = 0
            return
        }
        while !Task.isCancelled {
            // Back to the start without animating through the pill.
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { phase = -1 }
            try? await Task.sleep(for: .milliseconds(60))
            phase = 0
            try? await Task.sleep(for: .seconds(5))
            phase = 1
            try? await Task.sleep(for: .milliseconds(650))
        }
    }
}
