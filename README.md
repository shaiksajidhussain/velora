<div align="center">

<br/>

<img src=".github/assets/velora-icon.png" alt="VELORA app icon" width="160" />

# VELORA

### Your Music. Your Style. Your Rules.

A free, ad-free music player you can make your own.

<br/>

[![Release](https://img.shields.io/github/v/release/shaiksajidhussain/velora?style=for-the-badge&labelColor=0d1117&color=7c4dff)](https://github.com/shaiksajidhussain/velora/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/shaiksajidhussain/velora/total?style=for-the-badge&labelColor=0d1117&color=7c4dff)](https://github.com/shaiksajidhussain/velora/releases)
[![Stars](https://img.shields.io/github/stars/shaiksajidhussain/velora?style=for-the-badge&labelColor=0d1117&color=7c4dff)](https://github.com/shaiksajidhussain/velora/stargazers)
[![Forks](https://img.shields.io/github/forks/shaiksajidhussain/velora?style=for-the-badge&labelColor=0d1117&color=7c4dff)](https://github.com/shaiksajidhussain/velora/forks)
[![License](https://img.shields.io/github/license/shaiksajidhussain/velora?style=for-the-badge&labelColor=0d1117)](LICENSE)
[![Platforms](https://img.shields.io/badge/iOS_17%2B_%7C_Android_8%2B-0d1117?style=for-the-badge)](#requirements)
[![Tests](https://img.shields.io/github/actions/workflow/status/shaiksajidhussain/velora/tests.yml?branch=main&style=for-the-badge&labelColor=0d1117)](https://github.com/shaiksajidhussain/velora/actions/workflows/tests.yml)

<br/>

[Website](https://veloramusic.vercel.app) · [Playground](https://veloramusic.vercel.app/#/playground) · [Download](https://veloramusic.vercel.app/#/download) · [Product Hunt](https://www.producthunt.com/products/velora-8) · [Watch demo](https://youtube.com/shorts/hWYy5DSV__c) · [Join the beta](BETA_TESTING.md) · [Discussions](https://github.com/shaiksajidhussain/velora/discussions)

<br/>

<img src="assets/marketing/hero.webp" alt="VELORA on three phones, each with a different Home layout" width="860" />

</div>

> [!IMPORTANT]
> VELORA is not affiliated with, endorsed by, or connected to YouTube, Google or Apple in any way. Use it at your own discretion.

---

## Make the player yours

VELORA is a music player for iPhone, iPad and Android with 35 Home layouts, 13 Now Playing styles, 20 themes, seven lyrics styles and a Home Studio where every section gets its own layout. Explore every look in the [interactive Playground](https://veloramusic.vercel.app/#/playground) before installing anything.

VELORA is free software under GPL-3.0 and builds on earlier open-source projects, which are credited at the [bottom of this page](#credits).

<div align="center">
<img src=".github/assets/velora-layouts.webp" alt="All 35 VELORA Home layouts" width="860" />
</div>

### A different Home for every mood

<div align="center">
<img src="assets/marketing/home-layouts.webp" alt="A selection of real VELORA Home layouts" width="860" />
</div>

Build your own Home section by section, or shuffle the styles for a fresh mix.

### Now Playing, reimagined

<div align="center">
<img src="assets/marketing/player-trio.webp" alt="Three real VELORA Now Playing styles" width="860" />
</div>

Choose from cinematic artwork, a vinyl turntable, orbiting covers, focused typography and more.

### Discovery, appearance and library

<div align="center">
  <img src="assets/screenshots/discovery-explore.webp" alt="VELORA Explore screen" width="19%" />
  <img src="assets/screenshots/discovery-mood.webp" alt="VELORA mood discovery screen" width="19%" />
  <img src="assets/screenshots/discovery-search.webp" alt="VELORA search screen" width="19%" />
  <img src="assets/screenshots/appearance-sheet.webp" alt="VELORA appearance controls" width="19%" />
  <img src="assets/screenshots/library.webp" alt="VELORA music library" width="19%" />
</div>

Browse new music, search the catalogue, shape the interface and keep your library close.

## Try it in your browser

The [VELORA Playground](https://veloramusic.vercel.app/#/playground) is an interactive product preview with made-up songs. Explore Home layouts, Now Playing designs and supported appearance options on a virtual phone. It is a preview, not a streaming web app.

<div align="center">

[Open the Playground](https://veloramusic.vercel.app/#/playground) · [Explore layouts](https://veloramusic.vercel.app/#/playground) · [Join beta testing](BETA_TESTING.md)

</div>

## See VELORA in motion

<div align="center">
<a href="https://youtube.com/shorts/hWYy5DSV__c"><img src="assets/marketing/now-playing.webp" alt="Watch the official VELORA demonstration on YouTube" width="760" /></a>

[Watch the official demo on YouTube](https://youtube.com/shorts/hWYy5DSV__c)
</div>

## Product Hunt

VELORA is scheduled to launch on Product Hunt on **8 December 2026**. [Visit the verified product page](https://www.producthunt.com/products/velora-8) and share genuine feedback. The official launch badge will be added only when Product Hunt provides the real post ID.

<!-- PRODUCT_HUNT_BADGE: Add Product Hunt's official badge here after the launch post ID is available. -->
<!-- ALTERNATIVETO: The listing is awaiting approval. See docs/marketing/ALTERNATIVETO.md. -->


## Features

### Playback

- Search, browse and play the YouTube Music catalogue: Home, Explore, moods and genres, artist, album and playlist pages.
- Separate streaming quality for Wi-Fi and mobile data, plus a Dolby Atmos option.
- Optional add-on sources for lossless and Atmos streams, with YouTube Music as the fallback. Sources can be added, tested and reordered.
- Crossfade from 0 to 12 seconds, and Automix, which plans each transition from the beat grid and vocal activity of both tracks.
- Loudness normalization, skip silence, stereo widening and a built-in equalizer.
- A sleep timer: 15, 30, 45 or 60 minutes, or the end of the current track.
- An on-device song cache with an adjustable size limit.
- Stats for nerds on the now playing screen: codec, bitrate and the audio pipeline.

### Lyrics

- Synced lyrics with line and word highlighting, gathered from several providers: LRCLIB, Musixmatch, Genius, KuGou, PaxSenix, BetterLyrics, BiniLyrics, LyricsPlus, SimpMusic, Unison, Megalobiz and YouTube Music.
- Choose and reorder providers, adjust the timing offset, and translate lyrics into another language.
- Share selected lines as an image card.
- Lyrics are kept on the device per track.

### Library and offline

- Sign in with a Google account for your YouTube Music library, playlists and history. You can add several accounts and switch between personal and brand profiles.
- Download tracks for offline play, with metadata and lyrics written into the file.
- Import your own audio files from the Files app.
- Play music from SMB and WebDAV shares on your network.
- Export and import settings and listening history as a JSON file.

### Look and feel

- Animated cover art from Apple Music, Tidal, Spotify and a community index, on the player and on the lock screen.
- Player colours and background taken from the album artwork.
- A landscape player layout and iPad support.
- Five app icons to choose from in Settings.
- The interface is available in 16 languages.

### Social and integrations

- Listen Together: host a listening party and invite others with a code, a link or a QR code.
- Replay: listening statistics by period, with a shareable poster.
- Scrobbling to Last.fm and ListenBrainz.
- Discord Rich Presence with in-app Discord sign-in, showing the track, artist, progress and audio quality.

### System

- Lock screen and Control Center controls.
- Three Home Screen widgets, in small and medium sizes.
- A Share extension that opens YouTube and YouTube Music links in VELORA.
- App Intents for playback.
- A CarPlay interface. It needs Apple's CarPlay audio entitlement, which the project does not carry.

## Requirements

- iPhone or iPad running iOS 17 or later.
- A sideloading tool such as AltStore or SideStore. VELORA is not on the App Store.

## Install

VELORA is distributed as an IPA. Download it from the [website](https://veloramusic.vercel.app/#/download) or the [releases page](https://github.com/shaiksajidhussain/velora/releases), or add it as a source in AltStore or SideStore.

1. Install AltStore, SideStore or another app that reads AltStore sources.
2. Add this source:

   ```
   https://veloramusic.vercel.app/source.json
   ```

3. Install VELORA from the source.

To update, install the new version over the old one. Downloads, library and settings carry over.

New to sideloading? Read the full [iPhone and iPad guide](docs/installation/ios.md). Android users can follow the [Android guide](docs/installation/android.md). Common problems are covered in [installation troubleshooting](docs/installation/troubleshooting.md).

## Building from source

### What you need

- A Mac with Xcode 27.
- An Apple ID if you want to run the app on a device. The simulator needs no signing setup.

### Open the project

```sh
git clone https://github.com/shaiksajidhussain/velora.git velora-ios
cd velora-ios
open BitChord.xcworkspace
```

Open the workspace, not the `.xcodeproj`. It contains the app project and the `BitChordKit` package. Pick the `BitChord` scheme. Xcode resolves the two Swift package dependencies on first open.

### Signing for a device

The project uses automatic signing with no team set, and the maintainer's identifiers. To run on your own device:

1. Select your team under Signing & Capabilities for the `BitChord`, `BitChordWidgetExtension` and `BitChordShareExtension` targets.
2. Change the bundle identifiers to a prefix you own. The app is `com.music.bitchord`, the widget is `com.music.bitchord.widget` and the Share extension is `com.music.bitchord.share`. The extensions must keep the app's identifier as their prefix.
3. Change the app group `group.com.music.bitchord` in the three files under `App/Config/*.entitlements` and in `App/Shared/SharedConstants.swift`. The widget and the Share extension read the app's data through this group.

Do not commit these changes in a pull request.

### Optional keys

The app reads two optional build settings, `LASTFM_API_KEY` and `LASTFM_API_SECRET`, into its `Info.plist`. Without them the app builds and runs, but Last.fm sign-in and scrobbling and the genre chart in Replay stay unavailable. To use them, get a key from [Last.fm](https://www.last.fm/api/account/create) and pass both on the command line:

```sh
xcodebuild -workspace BitChord.xcworkspace -scheme BitChord \
  -destination 'generic/platform=iOS Simulator' \
  LASTFM_API_KEY=your_key LASTFM_API_SECRET=your_secret build
```

In Xcode, add them as user-defined build settings on the `BitChord` target, and keep them out of commits. No `.xcconfig` file is attached to the project.

The PaxSenix lyrics key is entered in the app under the lyrics sources, not at build time.

### Command line

The scripts in `scripts/` wrap the common builds. They can be run from any directory.

```sh
scripts/kit-test.sh                      # BitChordKit tests on the Mac, no simulator
scripts/kit-test.sh --filter LyricsTests # one module's tests
scripts/kit-build-ios.sh                 # compile BitChordKit for the iOS Simulator
scripts/app-build.sh                     # compile the app, extensions and test bundles
scripts/sim-test.sh                      # run the BitChord test plan on the "iPhone 16" simulator
scripts/make-ipa.sh                      # build an unsigned Release IPA in build/
scripts/verify-ipa.sh build/<file>.ipa   # check an IPA's signature and app-group entitlements
```

The scripts use `/Applications/Xcode.app` unless `DEVELOPER_DIR` is set. `JOBS=n` sets the number of parallel compile jobs. `BITCHORD_SIM_NAME` picks a different simulator for `sim-test.sh`, and extra arguments go to `xcodebuild`, for example `scripts/sim-test.sh -only-testing:BitChordTests`.

Tests that call real services are skipped unless `BITCHORD_LIVE_TESTS=1` is set, so the default run works offline.

## Project layout

```
BitChord.xcworkspace      open this
App/
  BitChord.xcodeproj      app, widget, Share extension and app-hosted test targets
  BitChord/               the SwiftUI app: screens, navigation, CarPlay, App Intents
  BitChordWidget/         Home Screen widgets
  BitChordShare/          Share extension
  Shared/                 code compiled into the app and both extensions
  BitChordTests/          app-hosted unit and view model tests
  BitChordUITests/        UI and end-to-end tests
  Config/                 Info.plists and entitlements
  BitChord.xctestplan     the scheme's test plan: BitChordTests and every BitChordKit test target
  BitChordE2E.xctestplan  the UI tests, some of which need the network
BitChordKit/              Swift package with all non-UI logic, one module per subsystem
  Sources/
    BitChordCore          shared models, settings, HTTP and logging
    InnerTube             YouTube Music API client, parser and Google sign-in
    StreamResolution      turns a video id into a playable audio stream
    Sources               add-on and JioSaavn sources, matching and fallback to YouTube
    PlaybackQueue         queue, shuffle, autoplay, history and sleep timer
    PlaybackPolicy        quality choice, upgrades, fallbacks and stats for nerds
    Playback              the AVPlayer engine, crossfade and system media controls
    AudioCache            on-disk cache for streamed audio
    AudioDSP              equalizer, loudness, skip silence and spatial audio
    Automix               transition planning with the beat and vocal models
    AutomixAnalyzer       C++ audio analyzer behind a C header
    Lyrics                lyrics providers, parsing, storage and translation
    Downloads             offline downloads, tagging and Files imports
    NetworkLibrary        SMB and WebDAV libraries
    ListenTogether        Listen Together client and invite links
    Integrations          Last.fm, ListenBrainz and Discord
    Replay                listening statistics and backup
    Canvas                animated cover art lookups
    Theming               colours taken from artwork
    BitChordTestSupport   test helpers, never shipped
  Tests/                  one test target per module
scripts/                  build, test and packaging scripts
docs/PORTING.md           feature checklist and porting decisions
```

The top of `BitChordKit/Package.swift` lists the Android source each module ports. Android paths in code comments are relative to `app/src/main/java/com/music/bitchord/` in the [upstream repository](https://github.com/kushagrasinghx/BitChord).

## Contributing

Contributions are welcome. Read the [contributing guide](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md) before you open a pull request. Pull requests target `main`. For anything larger than a bug fix, open an issue first.

## Community and project status

- [Beta testing](BETA_TESTING.md): try early builds and tell us what feels right or wrong.
- [Support](SUPPORT.md): installation help, questions and bug-reporting routes.
- [Roadmap](ROADMAP.md): what is available, in development and being considered.
- [Changelog](CHANGELOG.md): the listener-facing history of releases.
- [Security](SECURITY.md): report a vulnerability privately.
- [Press and marketing kit](docs/marketing/PRESS_KIT.md): verified facts, links and launch artwork.

## Credits

### Upstream projects

This app is a port of [BitChord](https://github.com/kushagrasinghx/BitChord) by [Kushagra Singh](https://github.com/kushagrasinghx), licensed under GPL-3.0. The design, the features and most of the behaviour come from that project, and the Android source is the reference for every module here. If you like the app, support the [upstream project](https://github.com/kushagrasinghx/BitChord).

Thanks also to the [contributors to BitChord for Android](https://github.com/kushagrasinghx/BitChord/graphs/contributors).

### Credited by the Android project

- [binimum](https://github.com/binimum/am-lyrics) for the Apple-style lyrics animation, which the iOS lyrics view ports from Android. binimum also runs the BiniLyrics and LyricsPlus services the app reads lyrics from.

### Third-party code and models

[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) lists every third-party work in this repository or linked into the app, with its licence. In short:

- [AMSMB2](https://github.com/amosavian/AMSMB2), which wraps libsmb2 (LGPL-2.1), for SMB shares.
- [ONNX Runtime](https://github.com/microsoft/onnxruntime-swift-package-manager) (MIT) to run the Automix models.
- [Orchard](https://github.com/SFG5453/Orchard) by SFG545. The Automix analyzer and several Automix files are ported from Orchard through BitChord for Android and stay under AGPL-3.0.
- The Beat This! beat model by CPJKU and the Open-Unmix vocals model by Inria and SigSep.
- Stream resolution follows NewPipe Extractor, InnerTubeX and zemer-cipher; the Discord integration ports Kizzy; the artwork colours port AndroidX Palette and ColorUtils.

### Services

Lyrics come from LRCLIB, Musixmatch, Genius, KuGou, PaxSenix, BetterLyrics, BiniLyrics, LyricsPlus, SimpMusic, Unison, Megalobiz and YouTube Music. Animated covers come from Apple Music, Tidal, Spotify, Boidu's public canvas service and a community canvas index. Listen Together uses the BitChord Listen Together backend from the Android project. Thanks to the people who run these services.

## Disclaimer and legal notice

VELORA is an independent, community-driven third-party audio player and client. It is not associated with Google LLC, YouTube, YouTube Music, Apple Inc. or any of their parent companies.

- **No media hosting.** VELORA does not host, upload or store copyrighted music. It plays files you import, files on your own network shares, and streams from public or user-authenticated APIs.
- **Fair use and API usage.** This software is made for personal research, education and fair use. You are responsible for making sure your use complies with your local copyright laws and the YouTube Terms of Service.
- **No guarantee of service.** VELORA does not guarantee that any third-party platform will keep working with it.
- **Copyleft.** VELORA is free software under GPL-3.0. Anyone may sell or redistribute copies, but every distribution must come with the corresponding source under the same license.

## License

VELORA is licensed under the [GNU General Public License v3.0](LICENSE). It builds on GPL-3.0 projects, so it carries the same license. The files ported from Orchard remain under the [GNU Affero General Public License v3.0](LICENSES/AGPL-3.0.txt), as their headers state. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for the full list.
