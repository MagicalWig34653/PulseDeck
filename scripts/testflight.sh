#!/usr/bin/env bash
# Archives the sandboxed App Store build (de.linolaske.PulseDeck.appstore) and uploads it to App Store Connect.
# Usage: scripts/testflight.sh <build-number>   (must be higher than every previous upload)
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/asc-auth.sh
build="${1:?usage: testflight.sh <build-number>}"
out=build/appstore
rm -rf "$out"
xcodebuild archive -project PulseDeck.xcodeproj -scheme PulseDeck-AppStore -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$out/PulseDeck.xcarchive" \
  CURRENT_PROJECT_VERSION="$build" "${ASC_AUTH[@]}"
xcodebuild -exportArchive -archivePath "$out/PulseDeck.xcarchive" \
  -exportOptionsPlist packaging/appstore/ExportOptions.plist -exportPath "$out/export" "${ASC_AUTH[@]}"
