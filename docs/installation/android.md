# Install VELORA on Android

VELORA for Android is installed from an APK file. It is **not** on Google Play yet.

| | |
|---|---|
| Android version | **Android 8.0 (API 26) or later** |
| Phones | 64-bit Android phones |
| Download size | about 86 MB |
| Where to get it | [GitHub Releases](https://github.com/shaiksajidhussain/velora-android/releases/latest) or the [website](https://veloramusic.vercel.app/#/download) |

## 1. Download the APK

1. Open the [latest Android release](https://github.com/shaiksajidhussain/velora-android/releases/latest) on your phone.
2. Under **Assets**, tap the file named `VELORA-Android-<version>-<build>.apk`.
3. Wait for the download to finish. Your browser may warn that this type of file can harm your device. That warning appears for every APK, and you can continue if you downloaded it from the links above.

Prefer the website? The [Download page](https://veloramusic.vercel.app/#/download) offers the same build.

## 2. Install it

1. Open the downloaded APK from your notification, your browser's downloads or the Files app.
2. If Android says **"For your security, your phone is not allowed to install unknown apps from this source"**, tap **Settings** and turn on **Allow from this source** for the app you used to open the file (your browser or Files app). Then go back.
3. Tap **Install**.
4. If Google Play Protect says the app is not from Google Play, that is expected, because VELORA is installed outside the store.
5. Tap **Open**.

## Permissions

VELORA asks for what a music player needs. Android shows some of these only when a feature needs them.

| Permission | Why |
|---|---|
| Internet, network state | Stream music, load lyrics and covers, check for updates. |
| Notifications | The playback controls in your notification shade. |
| Foreground service (media playback, data sync) | Keep music playing and finish downloads with the screen off. |
| Wake lock | Keep playback running when the phone is idle. |
| Modify audio settings | Equalizer and audio effects. |
| Bluetooth connect | Show and use your Bluetooth headphones or car. |
| Read audio files | Play and import music files stored on your phone. |
| Vibrate | Haptic feedback. |
| Install packages | Install a new version of VELORA from inside the app. |

## Update to a newer version

- **In the app:** open **Settings, Software Update**. VELORA checks for new versions and shows the release notes. Builds are checked against a SHA-256 checksum before they are offered.
- **By hand:** download the newer APK and install it over the old one. Your library and settings are kept.

VELORA has release, beta and alpha update channels. See [Beta testing](../../BETA_TESTING.md) to try new builds early.

Every build since 1.0.2 is signed with VELORA's permanent release key, so updates install over each other. If you still have a test build older than 1.0.2, uninstall it once and install the current one.

## Check your download (optional)

Each release has a `velora-release.json` file with the build's SHA-256 checksum. To compare it on a computer:

```sh
shasum -a 256 VELORA-Android-<version>-<build>.apk
```

## Something went wrong?

See [Troubleshooting](troubleshooting.md#android), or open an [installation issue](https://github.com/shaiksajidhussain/velora/issues/new?template=installation_issue.yml).
