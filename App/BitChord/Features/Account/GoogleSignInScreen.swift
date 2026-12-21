import BitChordCore
import InnerTube
import SwiftUI
import WebKit

/// Signing in to YouTube Music (ports auth/YtMusicLoginScreen.kt and the full-screen host MainActivity
/// wraps it in: a close button and the title).
///
/// Google's real sign-in page runs in a web view, so 2-step verification and passkeys work as they
/// do in Safari. When Google hands back to music.youtube.com the sign-in finishes by itself, with a
/// spinner over the page: the cookies come from WebKit's jar and the identity from the page's
/// `ytcfg`, and the account manager checks it answers as that profile before storing anything. If
/// that fails, the page is uncovered with a hint and "Use this profile".
struct GoogleSignInScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var session: GoogleSignInModel
    private let startsLoading: Bool

    /// - Parameters:
    ///   - startsLoading: false keeps the page from loading (tests draw the screen offline).
    ///   - session: tests pass one over a controller they can watch; nil makes the screen's own.
    init(startsLoading: Bool = true, session: GoogleSignInModel? = nil) {
        self.startsLoading = startsLoading
        _session = State(initialValue: session ?? GoogleSignInModel())
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            GoogleSignInWebView(controller: session.controller)
                .overlay {
                    if session.signingIn {
                        ProgressView(L10n.checking)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(.systemBackground))
                    }
                }
                .ignoresSafeArea(edges: .bottom)
        }
        .background(Color(.systemBackground))
        .onChange(of: session.pageReady) { _, ready in
            if ready { Task { await signInAutomatically() } }
        }
        .task {
            if startsLoading { await session.start() }
        }
        // Both ends of one pair: whatever takes the screen off and back on (a tab switch) must not
        // leave the page stopped.
        .onAppear { session.controller.resume() }
        .onDisappear { session.controller.tearDown() }
    }

    /// Android's row: close, the title with the hint under it, and the confirm button on the end.
    private var header: some View {
        HStack(spacing: 4) {
            Button {
                dismiss()
            } label: {
                Image(systemName: AppSymbol.close)
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .accessibilityLabel(L10n.close)

            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.signInYoutubeMusic)
                    .font(AppTheme.Typeface.title)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                if session.offersConfirm {
                    Text(session.captureFailed ? L10n.profileUnavailable : L10n.switchProfileHint)
                        .font(.inter(12, .regular, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .accessibilityIdentifier("signIn.hint")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if session.offersConfirm {
                Button(session.confirming ? L10n.checking : L10n.useThisProfile) {
                    Task { await confirm() }
                }
                .font(.inter(17, .medium, relativeTo: .body))
                .disabled(session.confirming)
                .padding(.horizontal, 8)
                .accessibilityIdentifier("signIn.useThisProfile")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.bar)
        .animation(Motion.fade, value: session.pageReady)
    }

    private func confirm() async {
        let accepted = await session.confirm { captured in
            await model.accounts.handleWebSession(captured, mode: .signIn)
        }
        guard accepted else { return }
        finish()
    }

    private func signInAutomatically() async {
        let accepted = await session.signInAutomatically { captured in
            await model.accounts.handleWebSession(captured, mode: .signIn)
        }
        if accepted { finish() }
    }

    private func finish() {
        Haptics.shared.play(.toggleOn)
        GoogleSignInModel.landAfterSignIn(router)
        dismiss()
    }
}

/// The sign-in screen's state: the WebKit controller, whether YouTube Music has loaded (which
/// starts the sign-in), and a confirmation in flight or refused.
@MainActor
@Observable
final class GoogleSignInModel {
    let controller: YouTubeLoginWebController
    private(set) var pageReady = false
    private(set) var confirming = false
    private(set) var captureFailed = false
    private var started = false
    /// The automatic sign-in is running.
    private(set) var signingIn = false
    private var triedAutomatically = false

    /// "Use this profile" is the fallback, shown only when the app isn't doing it by itself.
    var offersConfirm: Bool { pageReady && !signingIn }

    init(controller: YouTubeLoginWebController? = nil) {
        self.controller = controller ?? YouTubeLoginWebController(mode: .signIn)
        self.controller.onPageReadyChange = { [weak self] ready in self?.pageReady = ready }
    }

    /// Clears the browser's Google cookies (never visiting Google's logout, which would sign a
    /// saved account out on Google's side) and opens the sign-in page. Once only.
    func start() async {
        guard !started else { return }
        started = true
        await controller.start()
    }

    /// For tests: YouTube Music has (or hasn't) finished loading.
    func setPageReady(_ ready: Bool) { pageReady = ready }

    /// Takes the session from the page and hands it to `accept`. A page with nothing to take, or a
    /// session the account manager refuses, sets `captureFailed` and leaves the screen open.
    func confirm(capture: (() async -> Result<CapturedSession, WebSessionCaptureFailure>)? = nil,
                 accept: (CapturedSession) async -> Bool) async -> Bool {
        guard !confirming else { return false }
        captureFailed = false
        confirming = true
        defer { confirming = false }
        let outcome: Result<CapturedSession, WebSessionCaptureFailure>
        if let capture { outcome = await capture() } else { outcome = await controller.capture() }
        guard case .success(let captured) = outcome else {
            captureFailed = true
            return false
        }
        let accepted = await accept(captured)
        if !accepted { captureFailed = true }
        return accepted
    }

    /// Takes the profile the page shows without being asked, asking again while the page is still
    /// filling in its identity. Once per screen: after giving up or being refused, the button is
    /// the way in.
    func signInAutomatically(attempts: Int = 10, pause: Duration = .milliseconds(700),
                             capture: (() async -> Result<CapturedSession, WebSessionCaptureFailure>)? = nil,
                             accept: (CapturedSession) async -> Bool) async -> Bool {
        guard !triedAutomatically, !confirming else { return false }
        triedAutomatically = true
        signingIn = true
        defer { signingIn = false }
        for attempt in 0..<attempts {
            if attempt > 0 { try? await Task.sleep(for: pause) }
            // The screen was closed or left: don't sign anyone in behind their back.
            if controller.isTornDown {
                triedAutomatically = false
                return false
            }
            let outcome: Result<CapturedSession, WebSessionCaptureFailure>
            if let capture { outcome = await capture() } else { outcome = await controller.capture() }
            guard case .success(let captured) = outcome else { continue }
            let accepted = await accept(captured)
            if !accepted { captureFailed = true }
            return accepted
        }
        return false
    }

    /// Where a finished sign-in lands: the Library tab (MainActivity's `selectedTab = 2`).
    static func landAfterSignIn(_ router: AppRouter) {
        router.selectedTab = .library
    }

    /// Signing in from Account & integrations first closes it and Settings under it, as
    /// MainActivity's `onSignIn` does, so the finished sign-in doesn't return to them.
    static func closeAccountPages(_ router: AppRouter) {
        let tab = router.selectedTab
        let path = router.path(for: tab)
        if let first = path.firstIndex(where: { $0 == .settings || $0 == .account }) {
            router.setPath(Array(path[..<first]), for: tab)
        }
    }
}

/// Hosts the controller's `WKWebView`.
struct GoogleSignInWebView: UIViewRepresentable {
    let controller: YouTubeLoginWebController

    func makeUIView(context: Context) -> WKWebView {
        let webView = controller.webView
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
