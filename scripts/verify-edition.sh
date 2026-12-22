#!/usr/bin/env bash
# Checks a built PulseDeck.app for the updater: the Direct edition must ship Sparkle and its
# settings, the App Store edition must not contain any trace of it.
# Usage: scripts/verify-edition.sh <path/to/PulseDeck.app> direct|store
set -euo pipefail

app="${1:?usage: verify-edition.sh <app> direct|store}"
edition="${2:?usage: verify-edition.sh <app> direct|store}"
binary="$app/Contents/MacOS/PulseDeck"
plist="$app/Contents/Info.plist"
[[ -f "$binary" && -f "$plist" ]] || { echo "not an app bundle: $app" >&2; exit 66; }

fail() { echo "FAIL ($edition): $*" >&2; exit 1; }
key() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }

case "$edition" in
direct)
    [[ -d "$app/Contents/Frameworks/Sparkle.framework" ]] || fail "Sparkle.framework is missing"
    otool -L "$app"/Contents/MacOS/* | grep 'Sparkle.framework' >/dev/null || fail "binary does not link Sparkle"
    [[ "$(key SUFeedURL)" == http* ]] || fail "SUFeedURL is missing"
    [[ -n "$(key SUPublicEDKey)" ]] || fail "SUPublicEDKey is missing"
    for name in SUEnableAutomaticChecks SUAutomaticallyUpdate SURequireSignedFeed SUVerifyUpdateBeforeExtraction; do
        [[ "$(key $name)" == true ]] || fail "$name is not YES"
    done
    ;;
store)
    leftovers="$(find "$app" -iname '*sparkle*' -o -name 'Autoupdate' -o -name 'Updater.app')"
    [[ -z "$leftovers" ]] || fail "updater files in the bundle: $leftovers"
    # Debug builds keep the code in <name>.debug.dylib, so look at every binary in MacOS.
    for file in "$app"/Contents/MacOS/*; do
        if otool -L "$file" | grep -qi sparkle; then fail "$file links Sparkle"; fi
        if nm "$file" 2>/dev/null | grep -qE 'SPU(Updater|StandardUpdaterController)'; then fail "$file references Sparkle classes"; fi
    done
    if plutil -p "$plist" | grep -qE '"SU[A-Z]'; then fail "Sparkle keys in Info.plist"; fi
    ;;
*) echo "unknown edition: $edition" >&2; exit 64 ;;
esac
echo "OK: $edition edition ($app)"
