# Phase 4 — Audit (checkpoint 1) and still visuals (checkpoint 2)

Every number here is from the **iOS 26 simulator (iPhone 17 Pro) on a Mac**. Simulator CPU is the
Mac's CPU running the app, so treat it as relative. Energy impact, GPU time, thermal state, ProMotion
frame pacing and locked-screen playback cannot be measured on the simulator. They need the physical
iPhone, and device signing is still blocked (see "Not measured").

## How it was measured

- **Idle CPU**: launch with a fixed look (launch arguments), wait 12 s, then app CPU time over 20 s
  (`ps`) and RSS. Nothing is touched.
- **Playing CPU**: a UI test opens the player, taps Play, checks that the button reads Pause *and*
  the position advances, then records XCTCPUMetric over 10 s (5 iterations).
- **Where the time goes**: Time Profiler (`xctrace`) attached to the app, idle on Home and playing on
  Now Playing.

## Checkpoint 1 — what was costing energy

Ranked by measured cost:

| # | Source | Evidence | Status |
|---|---|---|---|
| 1 | Loading skeletons (`ShimmerBlock`, `SkeletonBlock`) kept a 60–120 fps `TimelineView` running after the content had loaded and the skeleton was off screen | Time Profiler on idle Home: the dominant stack. Idle Home 12.4 % → 0.8 % once paused off screen | Fixed in checkpoint 1 |
| 2 | Synced lyrics redraw text on the CPU every display-link frame, with no cap on a 120 Hz screen | ~20 % of playing samples in `LyricDrawingLayer.draw` | Capped at 60 fps (checkpoint 1) |
| 3 | Moving backgrounds (Aurora, Lava, Ocean, Cosmic, Dream, Silk Motion, Artwork Fusion) | 7–11 % idle CPU on Home | Removed (checkpoint 2) |
| 4 | 18 visual presets behind the glass/experience player layouts | 8–9 % idle CPU on a paused player | Removed (checkpoint 2) |
| 5 | Sleeve decorations (Nebula orbit motes, Emerald tide, Aurora glow) and Home heroes (Ken Burns posters, orbiting motes, tides) on 30 fps clocks | Nebula player 8.9 %, Emerald 8.3 % idle | Made still (checkpoint 2) |
| 6 | Living Cover: a 30 fps drift on every layout's cover while playing (on by default) | Present in every playing profile | Removed (checkpoint 2) |
| 7 | Library's Replay strip: a continuously orbiting mesh at 30 fps | Library idle 4.5 % | Made still (checkpoint 2) |
| 8 | Moving glass sweep and turning chrome rim | Part of Pure Liquid's 2–2.5× scroll cost | Made still (checkpoint 2) |

Things checked and found fine: palette extraction is cached and runs off the main thread; artwork is
downsampled per use (`ArtworkSize`); the loading sheen in the player controls runs only while loading.

## Checkpoint 2 — what was removed

Not hidden: removed. The rendering code, its clocks and its settings were deleted.

- **Backgrounds: 10 → 5, all still.** Theme Default, Pure OLED Black, Silk, Liquid Metal and Artwork
  Adaptive.
  - Silk and Liquid Metal are drawn once and flattened (`drawingGroup`).
  - Artwork Adaptive is three gradients from the cover's palette, with a 0.6 s cross-fade when the song changes.
  - Removed: Living Aurora, Liquid Lava, Ocean Flow, Cosmic Drift and Dream Flow (with their frame
    renderers, the background clock, the speed control and the motion gate).
- **Visual presets: removed** (all 18, the gallery, the Player Appearance strip, the Visual Studio
  and Profile links, the packs' preset and the Render Quality setting that only served them). The
  glass and experience player layouts now draw a still wash of the artwork's colours.
- **Living Cover: removed.** Covers no longer drift. Vinyl's record still turns while the song plays:
  it is the layout's identity. It is the only clock left on the player, and it is raised for the layout review.
- **Made still:**
  - the aurora mesh (Home Aurora Glass, the Library, detail pages);
  - every experience Home hero and card;
  - the sleeve decorations;
  - the Replay strip;
  - the glass sheen and the chrome rim.
- **Waveform layout**: its generated bar field is removed (a simulated waveform). Without it the
  layout is close to Classic, so the layout review proposes retiring it.
- **Kept:** synced lyrics with Living Lyrics (it lights the line being sung from the lyrics' own
  timings), the translation particles (a 0.5 s transition when a translation is toggled, from the
  upstream app), artwork and player transitions, and the launch animation.

### Migration

On launch the store removes the retired keys (`visualPreset`, `renderQuality`, `livingCover`,
`backgroundSpeed`). Saved backgrounds move as follows, and the new value is written back:

| Saved | Becomes |
|---|---|
| Silk Motion | Silk |
| Artwork Fusion | Artwork Adaptive |
| Living Aurora, Liquid Lava, Ocean Flow, Cosmic Drift, Dream Flow, or anything unknown | Theme Default |

Every other choice (theme, layouts, glass, brightness, intensity) is kept. This is unit-tested
(`testRetiredBackgroundsMigrate`, `testRetiredSettingsAreRemoved`).

## Results (simulator)

Idle, app CPU over 20 s after settling:

| Screen | Before (checkpoint 1 baseline) | After checkpoint 2 |
|---|---|---|
| Home Signature, static background | 12.4 % | 0.2 % |
| Home, Living Aurora → (now Silk / Liquid Metal / Artwork Adaptive) | 10.8 % | 0.2 % / 0.2 % / 0.3 % |
| Home, Pure Liquid pack | 11.7 % | 0.3 % |
| Home, Nebula pack | 9.4 % | 0.2 % |
| Home, Aurora Flow pack | — | 0.3 % |
| Now Playing paused, Aurora Glass (+ preset) | 8.4 % | 0.8 % |
| Now Playing paused, Nebula Glass | 8.9 % | 0.8 % |
| Now Playing paused, Liquid Emerald | 8.3 % | 0.8 % |
| Now Playing paused, Cinematic / Classic | 0.9 % | — (unchanged path) |
| Library, Replay strip | 4.5 % | 0.2 % |

Playing, app CPU time per 10 s (XCTCPUMetric, average of 5):

Not reported yet. The test now requires the playback position to advance before it measures. On the
current build the stream does not start on the simulator within 30 s, so every run was discarded.
A control run on `phase3-final` decides whether that is a simulator/stream limitation or a
regression (see the Phase 4 README).

Memory (RSS) is unchanged at about 400–500 MB once Home has loaded. Nothing in checkpoint 2
targeted memory; it is on the list for the optimisation checkpoint.

## Not measured

- **Energy impact, GPU, thermal state, frame pacing at 120 Hz, locked-screen playback.** These need
  the physical iPhone with Instruments (Energy Log, Core Animation FPS). Device signing still fails:
  the Xcode account sign-in is rejected and there is no provisioning profile. They will be reported
  separately as device results once that works.
- **Low Power Mode** cannot be switched on in the simulator. With nothing decorative left running,
  the remaining paths (lyrics, Vinyl) follow Reduce Motion and the app's Motion setting.
