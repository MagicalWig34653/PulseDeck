#!/usr/bin/env bash
# Proves a built app can start. First the signatures are checked without running anything: a launch
# that dyld refuses opens a crash dialog on the user's screen (2026-12-22: ad-hoc build, hardened
# runtime, "different Team IDs" for Sparkle). Only then the app is started with --launch-check, which
# loads all libraries and exits before any window, menu bar item or preference access.
# Usage: scripts/verify-launch.sh <path/to/App.app> [--release] [--open]
#   --release  also require Developer ID team, hardened runtime and library validation
#   --open     open the app afterwards in the background (use this to start test builds)
set -euo pipefail
usage="usage: verify-launch.sh <app> [--release] [--open]"
app="${1:?$usage}"
shift
release=0 open_app=0
for option in "$@"; do
    case "$option" in
    --release) release=1 ;;
    --open) open_app=1 ;;
    *) echo "$usage" >&2; exit 64 ;;
    esac
done
team_id="${TEAM_ID:-J2DU2P47XW}"
fail() { echo "FAIL (not launched): $*" >&2; exit 1; }

[[ -f "$app/Contents/Info.plist" ]] || { echo "not an app bundle: $app" >&2; exit 66; }
name="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
exe="$(cd "$app/Contents/MacOS" && pwd)/$name"

codesign --verify --deep --strict "$app" || fail "signature does not verify"

info() { codesign -dvv "$1" 2>&1; }
team() { info "$1" | sed -n 's/^TeamIdentifier=//p'; }
hardened() { info "$1" | grep -E '^CodeDirectory .*flags=0x[0-9a-f]+\([^)]*runtime' >/dev/null; }

main_team="$(team "$exe")"
validation=1
if codesign -d --entitlements - --xml "$exe" 2>/dev/null | grep 'com.apple.security.cs.disable-library-validation' >/dev/null; then
    validation=0
fi
if [[ $release == 1 ]]; then
    [[ "$main_team" == "$team_id" ]] || fail "app is signed by team '$main_team', expected $team_id"
    hardened "$exe" || fail "hardened runtime is off"
    [[ $validation == 1 ]] || fail "library validation is disabled"
fi
# With library validation, dyld loads only libraries of the app's own team; ad-hoc has none.
if hardened "$exe" && [[ $validation == 1 ]]; then
    while IFS= read -r -d '' file; do
        [[ "$file" != "$app/Contents/MacOS/$name" ]] || continue
        file -b "$file" | grep 'Mach-O' >/dev/null || continue
        other="$(team "$file")"
        [[ "$other" == "$main_team" && "$other" != "not set" ]] \
            || fail "different Team IDs: app '$main_team', ${file#"$app"/} '$other'"
    done < <(find "$app/Contents" -type f -print0)
fi

"$exe" --launch-check &
pid=$!
for _ in $(seq 100); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
done
if kill -0 "$pid" 2>/dev/null; then
    kill "$pid"
    echo "FAIL: the app did not leave the launch check within 10 s" >&2
    exit 1
fi
status=0
wait "$pid" || status=$?
[[ $status == 0 ]] || { echo "FAIL: launch check exited with status $status" >&2; exit 1; }
echo "OK: $app starts (team ${main_team}, library validation $([[ $validation == 1 ]] && echo on || echo off))"
# -g: never take the focus from whoever is working on this Mac.
[[ $open_app == 0 ]] || open -g -n "$app"
