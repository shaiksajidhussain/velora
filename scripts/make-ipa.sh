#!/bin/zsh
# Build a Release IPA for testers to sideload (AltStore, SideStore, Sideloadly, …): the app and its
# two extensions, ad-hoc signed with their entitlements so the sideloader re-signs them with the
# tester's own Apple ID and remaps the shared app group. No Apple Developer account is needed here.
#   scripts/make-ipa.sh            → build/VELORA-<version>-<build>.ipa
#   FLARESTORE=1 scripts/make-ipa.sh → build/VELORA-<version>-<build>-FlareStore.ipa, the same app with
#     Home Screen widgets that aren't configured by an App Intent (PLAIN_WIDGETS): FlareStore signs
#     everything with one borrowed profile, which the system's Shortcuts service refuses, so App Intent
#     widgets never get a timeline there. Their look is a setting in the app instead.
# JOBS=n caps parallel compile jobs (default 3), as in the other scripts.
set -euo pipefail
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
cd "$(dirname "$0")/.."

DERIVED=.derived-release
FLAGS=()
SUFFIX=""
if [ "${FLARESTORE:-0}" = 1 ]; then
  DERIVED=.derived-release-flarestore
  FLAGS=('SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) PLAIN_WIDGETS')
  SUFFIX="-FlareStore"
fi
# The packages already resolved for the Debug build are reused: resolving them afresh here crashed
# Xcode's package resolver.
PACKAGES=build/DerivedData/SourcePackages
RESOLVE=()
[ -d "$PACKAGES" ] && RESOLVE=(-scmProvider system -clonedSourcePackagesDirPath "$PACKAGES" -disableAutomaticPackageResolution)
xcodebuild build -workspace BitChord.xcworkspace -scheme BitChord -configuration Release "${RESOLVE[@]}" \
  -destination 'generic/platform=iOS' -derivedDataPath "$DERIVED" -jobs "${JOBS:-3}" -quiet \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" "${FLAGS[@]}"

APP="$DERIVED/Build/Products/Release-iphoneos/BitChord.app"
[ -d "$APP" ] || { echo "no app at $APP" >&2; exit 1; }
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$APP/Info.plist")

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"
STAGED="$STAGE/Payload/BitChord.app"

# Inside out: embedded frameworks, then each extension with its entitlements, then the app.
find "$STAGED" -name "*.framework" -type d -prune | while read -r fw; do
  codesign --force --sign - --timestamp=none "$fw"
done
codesign --force --sign - --timestamp=none --entitlements App/Config/BitChordWidget.entitlements \
  "$STAGED/PlugIns/BitChordWidgetExtension.appex"
codesign --force --sign - --timestamp=none --entitlements App/Config/BitChordShare.entitlements \
  "$STAGED/PlugIns/BitChordShareExtension.appex"
codesign --force --sign - --timestamp=none --entitlements App/Config/BitChord.entitlements "$STAGED"

mkdir -p build
OUT="build/VELORA-$VERSION-$BUILD$SUFFIX.ipa"
rm -f "$OUT"
(cd "$STAGE" && zip -qry - Payload) > "$OUT"
echo "$OUT ($(du -h "$OUT" | cut -f1))"
scripts/verify-ipa.sh "$OUT"
