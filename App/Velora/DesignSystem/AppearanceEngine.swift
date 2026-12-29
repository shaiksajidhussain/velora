import SwiftUI

// The global appearance engine (Phase 3.1). There is still one source of truth, `AppearanceStore`. This
// file derives what screens draw with from the environment that `appearanceRoot` writes:
// - `AppearanceTokens`: cards, strokes, shadows, glow and corner radius.
// - The backgrounds behind every tab live in BackgroundEngine.swift.

/// What a themed surface is drawn with, derived from the theme and the glass setting.
struct AppearanceTokens {
    let accent: Color
    var cardFill: Color
    var cardStroke: Color
    let shadow: Color
    let glow: Color
    var corner: CGFloat
    /// How much of the accent tints glass, 0…1.
    let glassTint: Double
    /// A custom theme's own corner, which replaces the card's designed one.
    var cornerOverride: CGFloat?

    init(theme: AppearanceTheme, glass: GlassIntensity) {
        accent = theme.accentColor
        let fill: Double = switch glass {
        case .reduced: 1
        case .standard: 0.82
        case .rich: 0.62
        }
        cardFill = theme.elevatedColor.opacity(fill)
        cardStroke = (theme.isDark ? Color.white : Color.black).opacity(glass == .rich ? 0.12 : 0.07)
        shadow = .black.opacity(theme.isDark ? 0.35 : 0.1)
        glow = theme.accentColor.opacity(glass == .reduced ? 0.15 : 0.32)
        corner = Space.cardCorner
        glassTint = switch glass {
        case .reduced: 0
        case .standard: 0.08
        case .rich: 0.16
        }
        cornerOverride = nil
        // A custom theme sets its own card colour, glass, border and corner.
        if let studio = theme.studio {
            let card = RGB(hexString: studio.card) ?? theme.elevated
            let text = RGB(hexString: studio.primaryText) ?? (theme.isDark ? RGB(hex: 0xFFFFFF) : RGB(hex: 0x000000))
            cardFill = card.color.opacity(studio.glassOpacity)
            cardStroke = text.color.opacity(0.03 + 0.3 * studio.borderIntensity)
            corner = studio.cornerRadius
            cornerOverride = studio.cornerRadius
        }
    }
}

extension EnvironmentValues {
    /// Tokens for the current theme and glass setting. Computed, so nothing can fall out of step.
    var appearanceTokens: AppearanceTokens { AppearanceTokens(theme: appearanceTheme, glass: glassIntensity) }

    /// Whether a global background is showing behind the window's pages, so their canvas turns
    /// clear. Set only at the window root: sheets keep their own canvas.
    @Entry var globalBackgroundActive: Bool = false

    /// Set on a page in a design line's layout: its cards take the line's surface.
    @Entry var cardLine: DesignLine? = nil
}

/// A card in the theme's surface colours: elevated fill, hairline stroke and soft shadow.
private struct ThemedCard<S: InsettableShape>: ViewModifier {
    let shape: S
    var glow = false
    @Environment(\.appearanceTokens) private var tokens
    @Environment(\.terminalSurface) private var terminal
    @Environment(\.cardLine) private var line

    func body(content: Content) -> some View {
        if let terminal {
            content
                .background(terminal.paper)
                .overlay { TerminalFrame(kit: terminal) }
        } else if let line {
            content.lineSurface(line)
        } else if let corner = tokens.cornerOverride {
            styled(content, RoundedRectangle(cornerRadius: corner, style: .continuous))
        } else {
            styled(content, shape)
        }
    }

    private func styled(_ content: Content, _ shape: some InsettableShape) -> some View {
        content
            .background(shape.fill(tokens.cardFill))
            .overlay(shape.strokeBorder(tokens.cardStroke, lineWidth: 0.5))
            .shadow(color: glow ? tokens.glow : tokens.shadow, radius: glow ? 18 : 10, y: glow ? 0 : 4)
    }
}

extension View {
    func themedCard(in shape: some InsettableShape = RoundedRectangle(cornerRadius: Space.cardCorner, style: .continuous), glow: Bool = false) -> some View {
        modifier(ThemedCard(shape: shape, glow: glow))
    }
}

/// Whether Low Power Mode is on, and how warm the device is, kept current. A phone on charge warms
/// up, and iOS slows the CPU and GPU as it does. From `.fair` (warm) the decorative motion (the
/// turning record, text sheens, loading shimmers, pulsing dots) holds still, as in Low Power Mode,
/// so the frames that are left go to scrolling and the player. Only from `.serious` (properly hot)
/// do the app's frame loops drop from 120 to 60 fps: dropped as soon as it was warm, the player
/// felt slow on a phone that was merely charging. It all returns when the phone cools.
@Observable
final class PowerState {
    static let shared = PowerState()
    private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    private(set) var thermal = ProcessInfo.processInfo.thermalState
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// Hold decorative motion still: Low Power Mode, or the device is hot.
    var reduced: Bool { lowPower || thermal.rawValue >= ProcessInfo.ThermalState.fair.rawValue }
    /// The frame rate the listener asked for: 60, 90 or 120. 120 is the phone's own best.
    var frameRate: Int = PowerState.storedFrameRate() {
        didSet {
            UserDefaults.standard.set(frameRate, forKey: PowerState.rateKey)
            governor.update(rate: frameRate)
        }
    }
    static let rateKey = "appearance.frameRate"
    static let limitKey = "appearance.limitTo60fps"
    private static func storedFrameRate() -> Int {
        let stored = UserDefaults.standard.integer(forKey: rateKey)
        if [60, 90, 120].contains(stored) { return stored }
        return UserDefaults.standard.bool(forKey: limitKey) ? 60 : 120
    }
    /// The 60 fps limit as one switch (the Personalisation schedule's "Smooth 60 fps").
    var limitTo60: Bool {
        get { frameRate == 60 }
        set { frameRate = newValue ? 60 : 120 }
    }
    /// Ask for no more than 60 fps: asked for, Low Power Mode, or the device is hot.
    var capFrameRate: Bool { frameRate <= 60 || lowPower || thermal.rawValue >= ProcessInfo.ThermalState.serious.rawValue }

    /// The range for a frame loop that would like ProMotion's 120 Hz.
    var fastFrameRange: CAFrameRateRange {
        if capFrameRate { return CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60) }
        return frameRate == 90 ? CAFrameRateRange(minimum: 60, maximum: 90, preferred: 90)
                               : CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    }
    @ObservationIgnored private lazy var governor = FrameRateGovernor(rate: frameRate)

    /// Starts the app-wide frame rate request (called once at launch).
    func startGovernor() { governor.update(rate: frameRate) }

    private init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PowerState.shared.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        })
        observers.append(center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PowerState.shared.thermal = ProcessInfo.processInfo.thermalState }
        })
    }
}


/// Asks the display for the chosen rate while the app is up: a display link that does no work but names the
/// range. iOS still decides (a phone without ProMotion stays at 60, Low Power Mode caps at 60 too).
final class FrameRateGovernor: NSObject {
    private var link: CADisplayLink?
    private var rate: Int
    private var observers: [NSObjectProtocol] = []

    init(rate: Int) {
        self.rate = rate
        super.init()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.update(rate: self.rate)
        })
        observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.stop()
        })
    }

    func update(rate: Int) {
        self.rate = rate
        stop()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        let value = Float(rate)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: min(value, 60), maximum: value, preferred: value)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {}
}
