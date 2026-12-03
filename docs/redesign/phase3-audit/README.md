# Phase 3.0 — theme audit

All 14 themes were captured on 9 screens (Home, Explore, Search, Library, Settings, Themes gallery,
artist page, Now Playing, Queue) on an iPhone 17 Pro simulator (device in Dark), 126 screenshots.
`before/` holds one contact sheet per screen. It was taken after the two test regressions below were
fixed, but before the visual fixes. `after/` holds reshoots of the screens that changed.

## Source of truth

`AppearanceStore` (persisted under `appearance.*`) is the only appearance manager. `appearanceRoot`
is applied once at the app root and once for each presented sheet, and writes the resolved theme,
glass, motion, tint and colour scheme into the environment. Screens read `\.appearanceTheme` and
`\.effectiveMotion` (Reduce Motion turns motion off). The upstream `settings.themeMode` only supplies
the Light/Dark fallback for the System theme.

## Findings and fixes

| # | Finding | Cause | Fix |
|---|---------|-------|-----|
| 1 | Under Light, Home's navigation bar, scroll view and tab bar took the device's Dark style (`ThemeWiringTests` failing since cp3) | The Home layout backdrop was drawn edge to edge under the Liquid Glass bar, and the tab stack pinned a scheme for each layout | The backdrop now stays out of the top safe area while it follows the theme; the tab-level pin applies only when Layout colours is on |
| 2 | Dark-designed Home/Library layouts (Cinematic, Future Glass, Aurora, Mosaic…) ignored the theme | Each layout always used its own canvas, accent and scheme | Layouts follow the theme by default. The new **Layout colours** toggle (Appearance hub) opts into the designed colours |
| 3 | Now Playing controls were light glass with white text under Light and Frost | `preferredColorScheme(.dark)` alone did not reach the player's materials | The player also sets the environment colour scheme to dark |
| 4 | The Themes gallery and the other gallery screens kept a plain black or white background | Pushed through `NavigationLink` rather than an app route, so they missed the themed canvas | `.themedCanvas()` on the hub and every gallery |
| 5 | Launch arguments such as `-appearance.livingCover NO` were ignored | The `YES`/`NO` strings in the argument domain were not read as Booleans | Flags are read with `bool(forKey:)` |
| 6 | `HomeFeedTests.testHomeDoesNotPageWhileTheTailIsOffScreen` failing with Signature as the default layout | Signature's taller hero row pushes the first page's last shelf off screen. Correctly, no request is made until the user scrolls | The test pins the layout its count was measured with; the paging logic is the same in every layout |

## Checked and unchanged

- **Explore, Search, Settings, artist page, Queue:** canvas, accent, tab bar and mini-player follow each theme.
- **Adaptive Artwork:** falls back to dark without artwork.
- **Custom:** uses the chosen accent.
- **Persistence:** keys round-trip (`AppearanceThemeTests`).
- **Now Playing and Queue:** dark by design in every theme.
- **Library "listening experience" card:** comes from upstream Replay and reads real local history. "1 minute, 0 plays" means a minute was listened to but no play passed the counting threshold; nothing is fabricated.

## Open

- `NowPlayingScreenTests.testClosingCarriesThePlayerOffTheWindowBeforeTheCoverGoesWithoutASlideOfItsOwn`
  fails at 3b61c51 (before Phase 3) and after it, in isolation and with any Home layout.
  - Its frames show the strip behind Home's navigation bar staying dark under the System theme on a
    light device, while the player closes and after it has gone.
  - Introduced in cp6–cp8. Being fixed before the phase report.
- Already failing at the upstream baseline cd02a57:
  - `SettingsReviewTests.testTheCacheSliderFollowsTheStoredLimit`
  - `SyncedLyricsPanelTests.testABreakOpensAndClosesWithThePageAndTheLineAfterItRestsAtTheFollowTop`
