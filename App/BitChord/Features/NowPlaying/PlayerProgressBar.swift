import SwiftUI

// Progress Bar Studio (Phase 5): nine ways to draw the playback position, all behind one seek
// gesture and the scrubber's one accessibility element (PlayerScrubberView). Every shape is drawn
// from the position alone. Wave and Spectrum are fixed shapes, never a reading of the audio, and
// nothing here runs a clock: the bar redraws only when the position (4×/s) or a drag changes it.

extension EnvironmentValues {
    /// The progress bar's style and options (AppearanceStore.progress).
    @Entry var progressOptions = ProgressOptions()
}

/// The bar, in the chosen style. Thin Line is the player's original hairline, kept as it was.
struct PlayerProgressBar: View {
    var value: Double
    var onChange: (Double) -> Void
    var onEnd: () -> Void = {}
    var onCancel: () -> Void = {}
    var loading = false
    var transitionWindow: ClosedRange<Double>?

    @Environment(\.progressOptions) private var options

    var body: some View {
        switch options.style {
        case .thinLine:
            PlayerThinSlider(value: value, onChange: onChange, onEnd: onEnd, onCancel: onCancel, loading: loading,
                             transitionWindow: transitionWindow, idleHeight: options.thickness + 2, activeHeight: options.thickness + 7,
                             tint: options.accent ?? Color.primary)
        case .circular:
            CircularProgress(value: value, onChange: onChange, onEnd: onEnd, onCancel: onCancel, options: options)
        default:
            LinearProgress(value: value, onChange: onChange, onEnd: onEnd, onCancel: onCancel, options: options)
        }
    }
}

// MARK: - Linear styles

private struct LinearProgress: View {
    var value: Double
    var onChange: (Double) -> Void
    var onEnd: () -> Void
    var onCancel: () -> Void
    let options: ProgressOptions

    @State private var dragging = false
    @GestureState private var touching = false

    /// The drawn band's height; the touch target is always at least 44 pt.
    private var band: CGFloat {
        switch options.style {
        case .wave, .silkCurve: 18
        case .spectrum: 22
        case .capsule: max(options.thickness * 2.5, 10)
        case .dots: 8
        default: max(options.thickness, 2)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let fraction = min(max(value, 0), 1)
            let tint = options.accent ?? Color.primary
            ZStack(alignment: .leading) {
                ProgressShape(style: options.style, thickness: options.thickness, band: band, width: width, fraction: fraction, tint: tint)
                    .frame(width: width, height: band)
                if options.showsThumb {
                    Circle()
                        .fill(tint)
                        .frame(width: dragging ? 18 : 12, height: dragging ? 18 : 12)
                        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                        .position(x: width * fraction, y: proxy.size.height / 2 + thumbLift(fraction: fraction))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touching) { _, touching, _ in touching = true }
                    .onChanged { gesture in
                        dragging = true
                        onChange(min(max(gesture.location.x / width, 0), 1))
                    }
                    .onEnded { _ in
                        dragging = false
                        onEnd()
                    }
            )
            .onChange(of: touching) { _, now in
                guard !now, dragging else { return }
                dragging = false
                onCancel()
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: max(band + 18, 44) - 10)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: dragging)
    }

    /// The thumb rides the curve on Silk Curve.
    private func thumbLift(fraction: Double) -> CGFloat {
        options.style == .silkCurve ? SilkCurve.y(fraction, height: band) - band / 2 : 0
    }
}

/// The still shapes behind the linear styles: a dim track and the same shape filled to `fraction`.
private struct ProgressShape: View {
    let style: ProgressStyle
    let thickness: CGFloat
    let band: CGFloat
    let width: CGFloat
    let fraction: Double
    let tint: Color

    var body: some View {
        let filled = width * fraction
        switch style {
        case .wave:
            filledMask(WavePath().stroke(style: StrokeStyle(lineWidth: max(thickness * 0.6, 2), lineCap: .round)), filled: filled)
        case .silkCurve:
            ZStack {
                SilkCurve().stroke(Color.primary.opacity(0.26), style: StrokeStyle(lineWidth: max(thickness * 0.6, 2), lineCap: .round))
                SilkCurve().trim(from: 0, to: fraction)
                    .stroke(tint, style: StrokeStyle(lineWidth: max(thickness * 0.6, 2), lineCap: .round))
            }
        case .spectrum:
            filledMask(SpectrumBars(), filled: filled)
        case .dots:
            filledMask(DotRow(count: 24), filled: filled)
        case .segmented:
            filledMask(Segments(count: 10, height: max(thickness, 3)), filled: filled)
        case .capsule:
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.22))
                Capsule().fill(tint).frame(width: max(filled, band))
            }
        default: // classic
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.26)).frame(height: thickness)
                Capsule().fill(tint).frame(width: max(filled, thickness), height: thickness)
            }
        }
    }

    /// The shape twice: dim, then in the tint up to the position.
    private func filledMask<S: View>(_ shape: S, filled: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            shape.foregroundStyle(Color.primary.opacity(0.26))
            shape.foregroundStyle(tint)
                .mask(alignment: .leading) { Rectangle().frame(width: filled) }
        }
    }
}

/// A fixed sine wave: decoration, the same for every song.
private struct WavePath: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let wavelength: CGFloat = 22
        let amplitude = rect.height * 0.3
        path.move(to: CGPoint(x: 0, y: rect.midY))
        var x: CGFloat = 0
        while x <= rect.width {
            path.addLine(to: CGPoint(x: x, y: rect.midY + sin(x / wavelength * 2 * .pi) * amplitude))
            x += 2
        }
        return path
    }
}

/// A gentle arc across the bar.
struct SilkCurve: Shape {
    static func y(_ t: Double, height: CGFloat) -> CGFloat {
        // A quadratic from the left foot to the right foot, peaking in the middle.
        height * 0.8 - CGFloat(4 * t * (1 - t)) * height * 0.6
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: Self.y(0, height: rect.height)))
        path.addQuadCurve(to: CGPoint(x: rect.width, y: Self.y(1, height: rect.height)),
                          control: CGPoint(x: rect.width / 2, y: rect.height * 0.8 - rect.height * 1.2))
        return path
    }
}

/// Fixed bars of a set pattern: decoration, never a spectrum of the audio.
private struct SpectrumBars: View {
    private static let heights: [CGFloat] = [0.35, 0.6, 0.45, 0.8, 0.55, 0.9, 0.4, 0.7, 0.5, 0.85, 0.3, 0.65,
                                             0.75, 0.45, 0.95, 0.5, 0.6, 0.35, 0.8, 0.55, 0.7, 0.4, 0.6, 0.3]
    var body: some View {
        GeometryReader { proxy in
            let count = Self.heights.count
            let gap: CGFloat = 3
            let bar = max((proxy.size.width - gap * CGFloat(count - 1)) / CGFloat(count), 1)
            HStack(alignment: .center, spacing: gap) {
                ForEach(0..<count, id: \.self) { i in
                    Capsule().frame(width: bar, height: proxy.size.height * Self.heights[i])
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

private struct DotRow: View {
    let count: Int
    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { i in
                    Circle().frame(width: min(proxy.size.height, 7))
                    if i < count - 1 { Spacer(minLength: 0) }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }
}

private struct Segments: View {
    let count: Int
    let height: CGFloat
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { _ in Capsule().frame(height: height) }
        }
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Circular

/// A ring with the elapsed time in it. Drag around the ring to seek; the scrubber's adjustable
/// action (±10 s) stays the VoiceOver way to move it.
private struct CircularProgress: View {
    var value: Double
    var onChange: (Double) -> Void
    var onEnd: () -> Void
    var onCancel: () -> Void
    let options: ProgressOptions

    @State private var dragging = false
    @GestureState private var touching = false

    private static let side: CGFloat = 58

    var body: some View {
        let tint = options.accent ?? Color.primary
        let fraction = min(max(value, 0), 1)
        ZStack {
            Circle().stroke(Color.primary.opacity(0.22), lineWidth: 5)
            Circle().trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: dragging ? 8 : 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if options.showsThumb {
                Circle().fill(tint).frame(width: 10, height: 10)
                    .offset(y: -Self.side / 2)
                    .rotationEffect(.degrees(fraction * 360))
            }
        }
        .frame(width: Self.side, height: Self.side)
        .padding(6)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($touching) { _, touching, _ in touching = true }
                .onChanged { gesture in
                    dragging = true
                    let centre = (Self.side + 12) / 2
                    let dx = gesture.location.x - centre, dy = gesture.location.y - centre
                    var angle = atan2(dx, -dy) // 0 at the top, clockwise
                    if angle < 0 { angle += 2 * .pi }
                    onChange(Double(angle / (2 * .pi)))
                }
                .onEnded { _ in
                    dragging = false
                    onEnd()
                }
        )
        .onChange(of: touching) { _, now in
            guard !now, dragging else { return }
            dragging = false
            onCancel()
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: dragging)
    }
}
