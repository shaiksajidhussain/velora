# Release description template

Copy this into the description of a new GitHub release and fill it in. It does not change old releases.

````markdown
## VELORA <version> (build <build>)

<One or two sentences on the main thing in this release.>

### Highlights

- **<Feature name>:** <what it does for the listener>

### New

- 

### Improved

- 

### Fixed

- 

### Known issues

- None known.   <!-- or list them -->

### Download

| Platform | File |
|---|---|
| Android 8.0 or later | `VELORA-Android-<version>-<build>.apk` (from the Android release) |
| iPhone and iPad, iOS 17 or later | `VELORA-iOS-<version>-<build>.ipa` |

The iPhone IPA is not signed for direct install. Install it with AltStore, SideStore or Sideloadly. The source feed is `https://veloramusic.vercel.app/source.json`.

### Install and update

- [Install on Android](https://github.com/shaiksajidhussain/velora/blob/main/docs/installation/android.md)
- [Install on iPhone and iPad](https://github.com/shaiksajidhussain/velora/blob/main/docs/installation/ios.md)
- Already installed? Open **Settings, Software Update** in the app.

### Checksums

SHA-256 of each file is in `velora-release.json`, attached to this release.

```
<sha256>  VELORA-iOS-<version>-<build>.ipa
```

### Feedback

- Found a bug? [Open a bug report](https://github.com/shaiksajidhussain/velora/issues/new?template=bug_report.yml)
- Have an idea? [Request a feature](https://github.com/shaiksajidhussain/velora/issues/new?template=feature_request.yml)
- Want to help test early builds? [Beta testing](https://github.com/shaiksajidhussain/velora/blob/main/BETA_TESTING.md)
````

## Notes

- Keep the notes in plain words about what the listener sees. The in-app updater shows them too.
- Pre-release (beta or alpha) builds: tick **Set as a pre-release**.
- Never edit or replace the files of a published release.
