#!/usr/bin/env bash
# Local release of the non-sandboxed build: Developer ID signature, notarization, stapling, signed
# Sparkle appcast, then attaches DMG and appcast to the GitHub release <tag>. GitHub never builds this.
# Usage: scripts/release-direct.sh v0.9.0 [xcodebuild settings…]   (creates the release if needed)
# Needs German release notes in docs/release-notes/<version>.md (or NOTES=<file>).
# Test runs: PUBLISH=0 (no GitHub), NOTARIZE=0, SPARKLE_KEY_FILE=<throwaway key> — see scripts/e2e-update.sh.
# One-time: xcrun notarytool store-credentials PulseDeck-Notary --key <p8> --key-id <id> --issuer <uuid>
#           generate_keys --account de.linolaske.PulseDeck   (docs/DISTRIBUTION.md)
set -euo pipefail
cd "$(dirname "$0")/.."
tag="${1:?usage: release-direct.sh <tag>}"
shift
version="${tag#v}"
out="${OUT:-build/direct}"
notes="${NOTES:-docs/release-notes/$version.md}"
[[ -f "$notes" ]] || { echo "release notes missing: $notes" >&2; exit 66; }
sparkle_account=de.linolaske.PulseDeck
sparkle_bin=build/spm/artifacts/sparkle/Sparkle/bin
repo_url=https://github.com/MagicalWig34653/PulseDeck
rm -rf "$out"
xcodebuild archive -project PulseDeck.xcodeproj -scheme PulseDeck -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$out/PulseDeck.xcarchive" \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M)" \
  DEVELOPMENT_TEAM=J2DU2P47XW CODE_SIGN_STYLE=Automatic -allowProvisioningUpdates \
  -clonedSourcePackagesDirPath build/spm -packageAuthorizationProvider netrc "$@"
xcodebuild -exportArchive -archivePath "$out/PulseDeck.xcarchive" \
  -exportOptionsPlist packaging/ExportOptions-DeveloperID.plist -exportPath "$out/export" -allowProvisioningUpdates
app="$out/export/PulseDeck.app"
scripts/verify-edition.sh "$app" direct
# Before notarizing and publishing: same team everywhere, library validation on, and the app starts.
scripts/verify-launch.sh "$app" --release
# The appcast must be signed with the key the app trusts, else no installed copy accepts the update.
if [[ -z "${SPARKLE_KEY_FILE:-}" ]]; then
  [[ "$("$sparkle_bin/generate_keys" --account "$sparkle_account" -p)" == \
     "$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$app/Contents/Info.plist")" ]] \
    || { echo "keychain key '$sparkle_account' does not match SUPublicEDKey" >&2; exit 65; }
fi
dmg="$out/PulseDeck-$version.dmg"
scripts/build-dmg.sh "$app" "$version" "$dmg"
if [[ "${NOTARIZE:-1}" == 1 ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "${NOTARY_PROFILE:-PulseDeck-Notary}" --wait
  xcrun stapler staple "$dmg"
  # Mount in the temp folder: mounting inside a checkout on an external volume is denied.
  mnt="$(mktemp -d)"
  hdiutil attach -nobrowse -quiet "$dmg" -mountpoint "$mnt"
  spctl -a -vv "$mnt/PulseDeck.app"
  hdiutil detach -quiet "$mnt"
fi
(cd "$out" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")

# Appcast last: stapling changes the DMG, so the EdDSA signature has to cover the final file.
feed="$out/appcast"
mkdir "$feed"
cp "$dmg" "$feed/"
cp "$notes" "$feed/PulseDeck-$version.md"
if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
  key=(--ed-key-file "$SPARKLE_KEY_FILE")
else
  key=(--account "$sparkle_account")
fi
"$sparkle_bin/generate_appcast" "${key[@]}" --embed-release-notes --link "$repo_url" \
  --download-url-prefix "${DOWNLOAD_URL_PREFIX:-$repo_url/releases/download/$tag/}" "$feed"

if [[ "${PUBLISH:-1}" != 1 ]]; then
  echo "==> Not publishing: $dmg, $feed/appcast.xml"
  exit 0
fi
assets=("$dmg" "$dmg.sha256" "$feed/appcast.xml")
if gh release view "$tag" >/dev/null 2>&1; then
  gh release upload "$tag" "${assets[@]}" --clobber
else
  gh release create "$tag" "${assets[@]}" --title "PulseDeck $version" --generate-notes
fi
# The app reads releases/latest/download/appcast.xml, which skips pre-releases.
gh release edit "$tag" --prerelease=false --latest
