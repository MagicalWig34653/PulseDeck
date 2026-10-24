#!/usr/bin/env bash
# Local release of the non-sandboxed build: Developer ID signature, notarization, stapling, then
# attaches the DMG to the GitHub release <tag>. GitHub never builds this.
# Usage: scripts/release-direct.sh v0.9.0   (creates the release if it does not exist yet)
# One-time: xcrun notarytool store-credentials PulseDeck-Notary --key <p8> --key-id <id> --issuer <uuid>
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/asc-auth.sh
tag="${1:?usage: release-direct.sh <tag>}"
version="${tag#v}"
out=build/direct
rm -rf "$out"
xcodebuild archive -project PulseDeck.xcodeproj -scheme PulseDeck -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$out/PulseDeck.xcarchive" \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M)" \
  DEVELOPMENT_TEAM=J2DU2P47XW CODE_SIGN_STYLE=Automatic "${ASC_AUTH[@]}"
xcodebuild -exportArchive -archivePath "$out/PulseDeck.xcarchive" \
  -exportOptionsPlist packaging/ExportOptions-DeveloperID.plist -exportPath "$out/export" "${ASC_AUTH[@]}"
dmg="$out/PulseDeck-$version.dmg"
scripts/build-dmg.sh "$out/export/PulseDeck.app" "$version" "$dmg"
xcrun notarytool submit "$dmg" --keychain-profile "${NOTARY_PROFILE:-PulseDeck-Notary}" --wait
xcrun stapler staple "$dmg"
spctl -a -t open --context context:primary-signature -v "$dmg"
(cd "$out" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")
if gh release view "$tag" >/dev/null 2>&1; then
  gh release upload "$tag" "$dmg" "$dmg.sha256" --clobber
else
  gh release create "$tag" "$dmg" "$dmg.sha256" --title "PulseDeck $version" --generate-notes
fi
