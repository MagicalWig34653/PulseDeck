#!/usr/bin/env bash
# Archives the sandboxed App Store build (de.linolaske.PulseDeck.appstore) and uploads it to App Store Connect.
# Signing and upload use the account signed in to Xcode (the notarization API key lacks cloud-signing permission).
# Usage: scripts/testflight.sh <build-number>   (must be higher than every previous upload)
set -euo pipefail
cd "$(dirname "$0")/.."
build="${1:?usage: testflight.sh <build-number>}"
out=build/appstore
rm -rf "$out"
xcodebuild archive -project PulseDeck.xcodeproj -scheme PulseDeck-AppStore -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$out/PulseDeck.xcarchive" \
  CURRENT_PROJECT_VERSION="$build" -allowProvisioningUpdates
scripts/verify-edition.sh "$out/PulseDeck.xcarchive/Products/Applications/PulseDeck.app" store
xcodebuild -exportArchive -archivePath "$out/PulseDeck.xcarchive" \
  -exportOptionsPlist packaging/appstore/ExportOptions.plist -exportPath "$out/export" -allowProvisioningUpdates
