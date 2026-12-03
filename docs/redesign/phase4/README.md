# Phase 4 — Refined Design & Performance Edition

Premium through layout, typography and artwork, not animation. Every number here is from the
iOS 26 simulator (iPhone 17 Pro) on a Mac; see [AUDIT.md](AUDIT.md) for how it was measured and what
could not be.

Counts: 20 themes · 5 still backgrounds · 10 Home layouts · 10 Now Playing layouts · 6 Library
layouts · 7 Experience Packs (Essential recommended). No visual presets; no moving backgrounds.

## What changed

**Checkpoints 1–2 (commit 5541526)** — the energy audit and the move to still visuals: loading
skeletons that kept animating off screen, uncapped lyric redraws, seven moving backgrounds, 18
visual presets, Living Cover, and clock-driven decorations were removed or made still. See AUDIT.md.

**Themes (20).** The originals kept (System, Light, Dark, Pure OLED Black, Adaptive, Custom Accent,
Amethyst, Crimson, Ocean, Emerald, Aurora) plus nine minimal ones: Porcelain, Carbon, Soft Sage,
Sandstone, Nordic, Midnight Ink, Rose Quartz, Espresso, Titanium. Every accent meets 4.5:1 on its
canvas. The theme reaches Home, Library, Profile, stats, collections and galleries; a layout uses its
own colours only when *Layout colours* is switched on (now also true of the Aurora Glass Library).

**Backgrounds (5, all still).** Theme Default, Pure OLED Black, Static Silk, Static Liquid Metal,
Artwork Adaptive (a 0.6 s cross-fade when the song changes, nothing else).

**Home layouts (10).** Each differs in structure, not only colour:

| Layout | Composition |
|---|---|
| VELORA Signature (default) | Arched hero, artwork-lit canvas, rounded-top shelves |
| Native Elegance | Large-title iOS rhythm, rounded cards |
| Cinematic | Edge-to-edge poster hero, 2:3 poster shelves |
| Mosaic Flow | Square-edged mosaics, one large tile and two small |
| Editorial Studio | Date eyebrow, serif "Today", 16:9 lead, numbered lists alternating with portrait cards |
| Cover Stories | Paged full-height story cards with a Play/Open action |
| Compact Daily | 2×3 shortcut grid, dense four-row lists |
| Modular Bento | Wide feature plus bento blocks, mirrored shelf to shelf |
| Artist First | Large circles with the credited artist, accent ring on the lead |
| Coverflow | Centred cover with tilted neighbours (position-driven only; no idle animation) |

**Now Playing layouts (10).** All keep every control, gesture, the lyrics and queue panes, and
accessibility. What changes is the artwork's size, shape and place, what fills the rest of its slot,
the backdrop, and how the controls are set:

| Layout | Artwork | Slot / backdrop | Controls |
|---|---|---|---|
| Cinematic (default) | Full-bleed banner (Full-bleed setting) | Artwork mesh | Standard |
| Classic | Square card | Artwork mesh | Standard |
| Vinyl | Record (turns only while playing and visible; stops when paused, closed, in Low Power Mode, with Reduce Motion or Motion off) | Blurred cover | Standard |
| Glass | Rounded, 86 % | Still palette wash | Transport on a glass capsule |
| Essential OLED | Small square, 72 % | True black; the mesh is not rendered | Compact |
| Full Bleed | Banner, always | Solid darkest cover colour, large title over the banner | Standard |
| Typography First | Small, top-left | Large serif title and artist fill the slot | Compact |
| Hi-Fi Studio | 56 %, top | Monospaced clock and measured format/bitrate/rate/channels ("—" until measured) | Compact, under a rule |
| Lyrics First | Opens on the lyrics | Blurred cover | Standard |
| Queue Focus | Opens on the queue | Blurred cover | Standard |

A unit test checks that no two player layouts share the same set of structural choices.

**Library (6 layouts)** kept: Standard, Aurora Glass, Mosaic Flow, Index, Liquid Glass, Poster Wall.

**Experience Packs (7).**

| Pack | Theme | Background | Home | Player | Library | Glass |
|---|---|---|---|---|---|---|
| Essential (recommended) | System | Theme Default | Compact Daily | Classic | Standard | Reduced |
| OLED | Pure OLED Black | Pure OLED Black | Signature | Essential OLED | Index | Reduced |
| Editorial | Porcelain | Theme Default | Editorial Studio | Typography First | Index | Standard |
| Cinema | Espresso | Artwork Adaptive | Cover Stories | Full Bleed | Poster Wall | Reduced |
| Studio | Carbon | Liquid Metal | Modular Bento | Hi-Fi Studio | Standard | Standard |
| Liquid | Midnight Ink | Silk | Coverflow | Glass | Liquid Glass | Rich |
| Soft | Soft Sage | Theme Default | Artist First | Lyrics First | Mosaic Flow | Standard |

**Galleries.** The Home and Now Playing galleries draw a still schematic per layout (shapes and the
playing cover), never a live layout, so ten tiles never build ten Homes or players. Visual Studio
lost its duplicate Motion/Glass section (one link to the Appearance hub instead) and shows a
*Recommended* badge on Essential.

## Migration

On launch every retired value is mapped to its nearest approved one and written back:

| Kind | Saved | Becomes |
|---|---|---|
| Theme | Midnight, Pure Liquid | Midnight Ink |
| | Obsidian | Carbon |
| | Liquid Chrome | Titanium |
| | Frost, Spatial Glass | Nordic |
| | Sunset | Crimson |
| | Living Cinema | Espresso |
| | Nebula Glass | Amethyst |
| | Liquid Emerald | Ocean |
| Home | Modern Luxury, Editorial Bento | Editorial Studio |
| | Living Cinema | Cover Stories |
| | Spatial Glass | Coverflow |
| | any other retired one | Signature |
| Player | Minimal | Essential OLED |
| | Immersive, Living Cinema, Mosaic Flow | Full Bleed |
| | Editorial | Typography First |
| | Lyrics Focus | Lyrics First |
| | Aurora Glass, Pure Liquid, Nebula Glass, Spatial Glass | Glass |
| | Aurora, Waveform, Aurora Flow, Liquid Chrome, Liquid Emerald | Classic |
| Background | see AUDIT.md | |

Unknown values fall back to the defaults. Retired settings keys (visual preset, render quality,
Living Cover, background speed) are deleted. A pack saved by Phase 3 reads as none; its parts are
kept. Unit-tested: `testRetiredThemesAndLayoutsMigrate`, `testRetiredBackgroundsMigrate`,
`testRetiredSettingsAreRemoved`.

## Performance and memory against Phase 3

See AUDIT.md for the tables. In short:

- **Idle CPU.** Same simulator, same saved state, Phase 3 build against Phase 4: Home 14.3 % → 0.8 %.
  Every new Home layout and every paused player layout idles at 0.8–0.9 %. Most of that floor is the
  audio output thread of the paused, restored song (present in both builds, in the playback engine,
  which this phase does not touch).
- **Footprint, Phase 3 → Phase 4:** Home 107 → 110 MB, Now Playing 123 → 98 MB, Library 125 → 101 MB,
  galleries 121 → 109–114 MB.
- **Memory.** The 400–500 MB figure was resident size, which counts shared system-library pages.
  The app's own physical footprint (what iOS counts against it) is 98–114 MB on every screen
  measured, including the galleries. Repeated navigation plateaus: after the first round loads the
  feeds and covers (about 250 MB, bounded by the 150 MB artwork cache), each further round of five
  added 0.2–0.3 MB. No leak was found, so no cache was shrunk and artwork quality is unchanged.
- **Playing CPU: not reported.** On this simulator the stream never starts: the position stays at
  0:00 for 30 s. The unchanged `phase3-final` build fails the same check, so this is a
  simulator/stream limitation, not a Phase 4 regression. CPU percentages are not battery figures;
  energy needs the device.

## Tests

- **Unit (BitChordTests):** 852 run, 1 skipped. New in Phase 4: migration of themes, Home and player
  layouts, backgrounds and retired keys; the five still backgrounds; pack contents and the
  recommended pack; structural distinctness of the player layouts; studio figure formatting. Only the
  two pre-existing failures remain: `SettingsReviewTests.testTheCacheSliderFollowsTheStoredLimit` and
  `SyncedLyricsPanelTests.testABreakOpensAndClosesWithThePageAndTheLineAfterItRestsAtTheFollowTop`.
- **UI (BitChordE2E, BitChordUITests without the performance class):** 17 run, 8 passed, 9 failed.
  The 9 are exactly the pre-existing set documented in Phase 3 (LyricsShareVerify, six
  PlayerDockVerify frame captures, PlaylistsVerify, QueueHistoryVerify); no new failure.
- **Performance UI tests** (run on demand): Home scrolls in Coverflow, Bento and Cover Stories, Library
  scroll, tab switching, launch, navigation memory growth, and the four playing tests (which discard
  runs where playback does not start; on this simulator, all of them).
- **Builds:** Debug (simulator) and Release (device, `generic/platform=iOS`) both succeed.
- **IPA:** `build/BitChord-1.0.2-9.ipa`, Release, ad-hoc signed for sideloading (no developer
  certificate). No configuration or token files are packaged.

## Screenshots and videos

- `screenshots/home-*.png` — the ten Home layouts; `screenshots/player-*.png` — the ten Now Playing layouts.
- `videos/coverflow-scroll.mp4`, `videos/bento-scroll.mp4` — Home scrolling (recorded during the UI scroll tests).
- `videos/tab-navigation.mp4` — tab switching across Home, Explore and Library.

## Verified where

Simulator only. Energy, GPU, thermal state, ProMotion frame pacing, Low Power Mode and locked-screen
playback need the physical iPhone; device signing is still blocked.
