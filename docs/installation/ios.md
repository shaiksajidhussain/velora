# Install VELORA on iPhone and iPad

VELORA for iOS is **not** on the App Store and **not** on TestFlight. You install it from an IPA file with a sideloading tool, which signs the app with your own Apple ID.

| | |
|---|---|
| iOS version | **iOS 17 or later**, iPhone or iPad |
| Download size | about 45 MB |
| Where to get it | [GitHub Releases](https://github.com/shaiksajidhussain/velora/releases/latest), the [website](https://veloramusic.vercel.app/#/download), or the source feed below |
| Source feed (AltStore, SideStore) | `https://veloramusic.vercel.app/source.json` |

## Signed or unsigned? What the IPA is

The IPA on the releases page is **ad-hoc signed**. It carries its entitlements but is not signed by Apple or by a paid developer account. That means:

- You **cannot** install it by tapping it on your phone, and it will not run if you only copy it over.
- A sideloading tool **re-signs** it with the Apple ID you give it, and then it installs like any other app on your phone.
- The tool also remaps the shared app group so the widgets and the Share extension work.

A build that installs by itself, such as one from the App Store or TestFlight, is a *signed* build. VELORA does not offer one at the moment.

## Choose a sideloading tool

These tools are made by other people, so follow each tool's own guide for its setup. VELORA does not control or endorse them.

| Tool | Needs | Notes |
|---|---|---|
| [AltStore](https://altstore.io) | A Mac or PC running AltServer on the same network | Add VELORA from its source feed. |
| [SideStore](https://sidestore.io) | A computer for the first setup | Refreshes on the phone afterwards. Add VELORA from its source feed. |
| [Sideloadly](https://sideloadly.io) | A Mac or PC and a USB cable | Open the downloaded IPA in it. |

### With AltStore or SideStore (recommended, because it also updates)

1. Install and set up the tool following its guide.
2. In the tool, add a **source** and enter `https://veloramusic.vercel.app/source.json`.
3. Open VELORA in the source and tap **Free** or **Install**.
4. Turn on Developer Mode if iOS asks (see below).

### With Sideloadly

1. Download `VELORA-iOS-<version>-<build>.ipa` from the [latest release](https://github.com/shaiksajidhussain/velora/releases/latest).
2. Connect your iPhone, open Sideloadly and drag the IPA onto it.
3. Enter your Apple ID and press **Start**.

## After the app is installed

1. **Developer Mode:** if iOS asks, open **Settings, Privacy & Security, Developer Mode**, turn it on and restart your iPhone when it says so.
2. **Trust:** if iOS says the developer is not trusted, open **Settings, General, VPN & Device Management** and trust your Apple ID.
3. Open VELORA.

## Free Apple ID limits

With a free Apple ID, Apple signs an app for **about 7 days**, and limits how many sideloaded apps you can have at once. Open your sideloading tool to refresh VELORA before it expires. SideStore and AltStore can do this for you in the background when they are set up for it. Apple sets these limits, and they can change.

## Update to a newer version

- **In the app:** open **Settings, Software Update**. VELORA checks for new versions and shows the release notes.
- **With AltStore or SideStore:** pick the update in your source. Your library, downloads and settings carry over.
- **By hand:** install the newer IPA over the old one with the same tool and Apple ID.

VELORA has release, beta and alpha update channels. See [Beta testing](../../BETA_TESTING.md).

## Check your download (optional)

Each release has a `velora-release.json` file with the build's SHA-256 checksum. To compare it on a Mac:

```sh
shasum -a 256 VELORA-iOS-<version>-<build>.ipa
```

## Something went wrong?

See [Troubleshooting](troubleshooting.md#iphone-and-ipad), or open an [installation issue](https://github.com/shaiksajidhussain/velora/issues/new?template=installation_issue.yml).
