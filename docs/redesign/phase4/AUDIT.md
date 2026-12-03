# Phase 4 — Audit, still visuals and memory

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

Playing CPU: **not reported — simulator limitation.** The playing test taps Play and then requires
the position to advance before it measures. On this simulator the stream never starts (the
scrubber stays at `0:00, -3:30` for 30 s), so every run was discarded. The same test against the
unchanged `phase3-final` build fails the same way (`testPlayingClassic`: "the position did not
advance"), so it is not a Phase 4 regression. The earlier "playing" figures in Phase 3 were taken
without this check and are not comparable. No CPU percentage here is a battery figure.

### After the new layouts (checkpoint 4)

A song restored in the queue (paused) on every run, both builds on the same simulator:

| Screen | Phase 3 build | Phase 4 |
|---|---|---|
| Home, Signature | 14.3 % | 0.8 % |
| Home, each of the six new layouts | — | 0.8 % |
| Now Playing paused, each of the ten layouts | — | 0.8–0.9 % |

Time Profiler on idle Phase 4 Home: 73 % of samples are the audio output thread
(`HALC_ProxyIOContext::IOWorkLoop`, the mixer render) of the paused song; the UI's share is a few
samples. That thread belongs to the playback engine and is present in both builds; it is recorded
here as a finding for the playback work, not changed in this phase.

## Memory (checkpoint 5)

The 400–500 MB quoted before was resident size (RSS), which includes the shared, clean pages of
the system libraries every app maps. The figure iOS uses against an app is its physical footprint
(`footprint`, the same number Xcode's memory gauge shows):

| Screen (after 15 s) | Footprint | Decoded images (CG Image) | RSS |
|---|---|---|---|
| Home, Signature | 110 MB | 21 MB | 460 MB |
| Home, Mosaic Flow | 105 MB | 14 MB | 469 MB |
| Now Playing, Glass | 98 MB | 2.4 MB | 472 MB |
| Library | 101 MB | 2.7 MB | 473 MB |
| Home layout gallery (10 tiles) | 114 MB | 12 MB | 497 MB |
| Player layout gallery (10 tiles) | 109 MB | 7.8 MB | 491 MB |

Growth over repeated navigation (`PerformanceUITests.testNavigationMemoryGrowth`: Home scroll,
every tab, the player opened and closed, five rounds per iteration, XCTMemoryMetric):

| Iteration | Physical memory added | Absolute |
|---|---|---|
| 1 (first visit to every screen) | 71 MB | 264 MB |
| 2 | 0.28 MB | 264 MB |
| 3 | 0.18 MB | 264 MB |

Sampled every 5 s alongside, the footprint rose from 106 MB to about 250 MB as the feeds and covers
loaded, then held flat for the rest of the run. No leak, retained player, or retained gallery was
found. What was checked:

- **Artwork cache**: decoded covers in an `NSCache` costed in decoded bytes, 20 % of RAM capped at
  150 MB, purged by the system under memory pressure. A 100 MB disk cache under Caches, trimmed on
  launch.
- **Downsampling**: each cover is decoded for the box it is drawn in (`ArtworkSize`), with ImageIO
  thumbnails. The same cover at two sizes is two bitmaps, by design (a row and the player).
  Concurrent requests share one download and one decode.
- **Galleries**: still schematics, no live layouts; opening one costs under 10 MB.
- **Offscreen layouts**: only the chosen Home, Library and player layouts are built.

Nothing was shrunk, since nothing was leaking: lowering the artwork cache would make scrolling
reload covers. Memory warnings are left to `NSCache`'s own purge.

## Not measured

- **Energy impact, GPU, thermal state, frame pacing at 120 Hz, locked-screen playback.** These need
  the physical iPhone with Instruments (Energy Log, Core Animation FPS). Device signing still fails:
  the Xcode account sign-in is rejected and there is no provisioning profile. They will be reported
  separately as device results once that works.
- **Low Power Mode** cannot be switched on in the simulator. With nothing decorative left running,
  the remaining paths (lyrics, Vinyl) follow Reduce Motion and the app's Motion setting.
