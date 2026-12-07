# Installation troubleshooting

Find your problem below. If it is not here, open an [installation issue](https://github.com/shaiksajidhussain/velora/issues/new?template=installation_issue.yml) and tell us the tool, the error and your phone.

Never post your Apple ID password, any sign-in token or a verification code anywhere.

## iPhone and iPad

**VELORA stopped opening after about a week.**
Apps signed with a free Apple ID last about 7 days. Open AltStore, SideStore or Sideloadly and refresh VELORA. Your library and settings are kept.

**iOS says "Developer Mode" is needed, but I cannot find it.**
The switch appears in **Settings, Privacy & Security** only after a sideloaded app has been installed. Install VELORA first, then look again, turn it on and restart.

**"Untrusted developer" or "Unable to verify app".**
Open **Settings, General, VPN & Device Management**, choose your Apple ID and tap **Trust**.

**The sideloading tool says I have too many apps or App IDs.**
A free Apple ID can only have a few sideloaded apps and App IDs at a time, and VELORA uses extra IDs for its widgets and Share extension. Remove an app you no longer use from the tool, wait a few days if Apple's weekly App ID limit was reached, and try again.

**The widgets or the Share extension do not appear.**
They are separate parts of the app and need to be signed too. Reinstall VELORA with the tool and make sure it signs all of its extensions, then add the widget from the Home Screen's edit menu.

**I tapped the IPA and nothing happened.**
The IPA cannot be installed by tapping it. Use a sideloading tool. See [Install on iPhone](ios.md).

**I get a certificate or "profile" error.**
Delete VELORA, restart the phone, and install it again with the same Apple ID. Do not mix several Apple IDs for the same app.

**The app asked me to update, but the tool does not show a new version.**
Refresh the source in AltStore or SideStore, or install the newer IPA by hand.

## Android

**"App not installed".**
Common causes: there is not enough free space (VELORA is about 86 MB), a copy signed with a different key is already installed, or the download is damaged. Free some space, download the APK again, and if an older test build is installed, uninstall it once first.

**An older test build is installed and the new one will not install over it.**
Builds before 1.0.2 were signed with a different key. Uninstall the old build once, then install the current one. Every update after that installs in place.

**"Your phone is not allowed to install unknown apps from this source".**
Tap **Settings** on that message and allow the app you opened the APK from (your browser or Files app) to install apps.

**Google Play Protect warns about the app.**
VELORA is installed outside Google Play, so Play Protect shows a warning for any such app. You can choose to install anyway if you downloaded it from the links in these guides.

**"There was a problem parsing the package".**
The download is incomplete, or your Android is older than 8.0. Download it again on a stable connection and check your Android version in Settings.

**The in-app update cannot install.**
Allow VELORA itself to install unknown apps in your phone's settings, then try again, or install the new APK by hand.

## Both

**Check that the file is the real one.**
Compare the SHA-256 checksum from the release's `velora-release.json` with your file: `shasum -a 256 <file>` on Mac or Linux, or `Get-FileHash <file>` in Windows PowerShell.

**Playback or lyrics do not work after installing.**
That is not an install problem. Open a [playback issue](https://github.com/shaiksajidhussain/velora/issues/new?template=playback_issue.yml).
