# Phase 3 — Experiences, branding and performance

Approved experiences (seven): Pure Liquid, Aurora Flow, Living Cinema, Liquid Chrome, Nebula Glass,
Liquid Emerald, Spatial Glass. Crimson Eclipse was withdrawn; the other themes and every saved
preference are kept.

Counts: 21 themes · 15 Home layouts · 19 Now Playing layouts · 6 Library layouts · 18 visual presets ·
10 backgrounds · 7 Experience Packs. Each part is chosen and saved independently; a pack only sets
them together (`AppearanceTests` checks there are no superficial duplicates).

## What changed in 3.7

- **Branding.** Home's bar shows the VELORA logo and the spaced wordmark on the left, and a round
  palette button next to the account photo on the right. Search keeps its own tab, so there is no
  second search button. The large title keeps "Feel every sound." as its subtitle. Detail pages don't repeat the wordmark.
- **Appearance sheet** (the palette button): Experience Packs plus live previews of the current
  theme, background, Home, Now Playing and Library layouts, and Visual Studio. Each tile opens its full gallery.
- **Launch.** A native SwiftUI eclipse mark: the glow rises, the ring draws, light sweeps across, then the wordmark and
  tagline appear (~1.1 s). It sits over the app while the app loads underneath, takes no touches, plays once per
  process (not on return from background) and has no shaders. The system launch screen uses the same colour
  (`LaunchBackground`), so there is no flash. Reduce Motion shows the finished mark and fades it out.
- **Now Playing.**
  - The "Generated motion" badge and the floating layout button are gone from the player. Both now live in
    **Player Appearance**, opened from the song's ••• menu, with:
    - live layout and preset previews;
    - background intensity;
    - Living Cover;
    - a plain sentence saying whether the layout's motion is generated (it never analyses the audio).
  - The big glass panel around all the controls is gone. Glass layouts float only the transport on a capsule,
    Liquid Chrome draws a polished hairline, and the rest draw the controls straight on the artwork.
  - Each layout has its own cover anchor: Emerald high, Spatial low, Chrome off-centre.
  - The title marquee now holds for 3 s, rests 8 s between passes and fades at soft edges instead of hard-cutting.
- **Adaptive artwork backgrounds.** Washes that would read as mud (low-chroma beige, tan, brown or grey) are
  calmed to a neutral charcoal and lit by a cool secondary glow. Vivid washes get a light lift. The change eases over
  0.9 s with the track change. The artwork itself is never filtered. There is a user setting for background intensity.
- **Library.** VELORA's Smart Collections are back: On Repeat, Your Top Songs and Forgotten Favourites,
  built only from the Replay data recorded on the device. A collection with nothing that qualifies is not shown.
  "After Midnight" was not ported: Replay keeps hours of the day only in total, not per track.

## Performance (iPhone 17 Pro simulator, XCTest metrics, 3 iterations each)

Simulator numbers are relative; they are not device measurements. Hitch metrics are not reported on
the simulator, so scroll cost is shown as app CPU time and scroll duration.

App CPU time while scrolling Home (4 fast swipes), and launch:

| Test | Baseline run | Second run (after the lead-card sweep change) |
|---|---|---|
| Home scroll, Signature (static) | 1.54 s | 2.00 s |
| Home scroll, Aurora Flow | 2.17 s | 2.61 s |
| Home scroll, Living Cinema | 2.20 s | 2.13 s |
| Home scroll, Pure Liquid | 3.80 s | 5.65 s |
| Library scroll, Liquid Glass (duration) | failed to launch | 1.25 s |
| Tab switching with Aurora (CPU / wall) | 3.10 s / 4.90 s | not completed (run interrupted) |
| Cold launch (XCTApplicationLaunchMetric) | 1.65 s | 1.58 s |

The second run was slower across the board, including the unchanged static layout (+30 %): the Mac
was busier. Run-to-run noise on the simulator is larger than the lead-card change, so no gain is
claimed for it. What the numbers do show consistently is that Pure Liquid Home costs about 2–2.5×
the static layout to scroll, and the animated layouts more than static ones — the input for Phase 4.

Earlier fixes in this phase, measured by app-process CPU while idle on screen (12 s samples):

| Change | Before | After |
|---|---|---|
| Pure Liquid Home: per-card 30 fps TimelineView → Core Animation repeat | 87.5 % | 11.6 % |
| Living Aurora background (clock-driven MeshGradient) | — | 9.7 % |
| Liquid Lava · Battery Saver · Motion off | 11.0 % · 5.5 % · 0 % | — |

Animations reduced for performance:
- Shelf cards in Pure Liquid Home and the Liquid Glass Library no longer each run a moving
  reflection. Only the lead card of each shelf sweeps; the others keep a still highlight.

Motion pauses when the player covers the screen, when a tab is off screen, when the app is in the
background, with Motion off and in Low Power Mode (unit-tested gate). Reduce Motion shows still frames.
Low Power Mode cannot be switched on in the simulator, so it is covered by the gate's tests and by
the equivalent Motion off setting.

## Tests

Unit tests (BitChordTests): 848 passed; 2 failed, both pre-existing (below).

Pre-existing failures, also failing before Phase 3:
- `SettingsReviewTests.testTheCacheSliderFollowsTheStoredLimit`
- `SyncedLyricsPanelTests.testABreakOpensAndClosesWithThePageAndTheLineAfterItRestsAtTheFollowTop`
  (frame timing; `testRowsBelowTheNewLineTrailTheScrollThenCatchUp` in the same file is flaky under load)

UI tests (BitChordE2E plan, BitChordUITests): 15 passed, 9 failed. The same 9 fail on the code from
before Phase 3.3 (4e409b1, run on the same simulator), so none is a Phase 3 regression:
LyricsShareVerifyTests.testPickingLinesAndSendingTheCard (invalid `label.length` query predicate in
the test), six PlayerDockVerifyTests frame-capture checks, PlaylistsVerifyTests
.testTickingTwoPlaylistsAddsToBothWithOneNotice and QueueHistoryVerifyTests
.testPreviouslyPlayedListedAboveNowPlaying. The verify launch helper now pins the default look, so a
look saved on the simulator cannot leak into these checks, and the launch mark is skipped under
`-uitesting`.

## Videos

- `videos/launch-animation.mp4` — cold launch into Home (Aurora Flow).
- `videos/aurora-flow-home.mp4`, `videos/pure-liquid-home.mp4`, `videos/liquid-chrome-player.mp4`.

## Verified where

Everything above was verified on the iOS 26 simulator (iPhone 17 Pro) only. Nothing has been
checked on a physical device: frame pacing, thermal behaviour, ProMotion and Low Power Mode need a
device pass.
