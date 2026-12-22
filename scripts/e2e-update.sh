#!/usr/bin/env bash
# End-to-end test of the self-update (macOS, needs the Developer ID account in Xcode): builds two test
# versions with release-direct.sh, installs the older one, serves the newer one from localhost and
# waits until the app has replaced itself and relaunched. Publishes nothing. Uses its own bundle ID
# and a throwaway signing key, so an installed PulseDeck and the real key stay untouched.
# Usage: scripts/e2e-update.sh [--skip-build]   (NOTARIZE=0 skips notarizing the newer build)
set -euo pipefail
cd "$(dirname "$0")/.."
work="$PWD/build/e2e"
bundle=de.linolaske.PulseDeck.updatetest
port="${PORT:-8765}"
url="http://127.0.0.1:$port"

if [[ "${1:-}" != --skip-build ]]; then
  rm -rf "$work"
  mkdir -p "$work"
  public="$(swift scripts/sparkle-test-key.swift "$work/test-key")"
  build() { # <version> <notarize>
    printf '## Neu in PulseDeck %s\n\n- PulseDeck sucht jetzt selbst nach neuen Versionen und installiert sie.\n- Neue Einstellungen unter „Updates“: automatisch suchen, automatisch installieren, jetzt suchen.\n' "$1" > "$work/$1.md"
    OUT="$work/$1" NOTES="$work/$1.md" PUBLISH=0 NOTARIZE="$2" SPARKLE_KEY_FILE="$work/test-key" \
      DOWNLOAD_URL_PREFIX="$url/" scripts/release-direct.sh "v$1" PRODUCT_BUNDLE_IDENTIFIER="$bundle" \
      SPARKLE_FEED_URL="$url/appcast.xml" SPARKLE_PUBLIC_KEY="$public"
  }
  build 0.9.0 0
  build 0.9.1 "${NOTARIZE:-1}"
fi

# Not inside the checkout: on an external volume macOS asks for permission before the updater may
# write there, which never happens for an app in an Applications folder.
target="$HOME/Applications/PulseDeck-updatetest"
installed="$target/PulseDeck.app"
if ps -axo command= | grep -F "$target/" | grep -v grep >/dev/null; then
  echo "a test instance is still running from $target; quit it first" >&2
  exit 70
fi
rm -rf "$target"
mkdir -p "$target"
ditto "$work/0.9.0/export/PulseDeck.app" "$installed"
defaults delete "$bundle" >/dev/null 2>&1 || true
# The test copy shows neither a Dock icon nor a menu bar item on the user's screen.
defaults write "$bundle" hideDockIcon -bool YES
defaults write "$bundle" showMainWindowAtLaunch -bool NO
defaults write "$bundle" hideMenuBarItemForTests -bool YES

version() { /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$installed/Contents/Info.plist" 2>/dev/null || true; }
# Only processes started from the test folder; never matches an installed PulseDeck.
app_pid() { ps -axo pid=,command= | awk -v exe="$installed/Contents/MacOS/PulseDeck" 'index($0, exe) && !found++ {print $1}'; }

python3 -I -u -m http.server "$port" --bind 127.0.0.1 --directory "$work/0.9.1/appcast" > "$work/server.log" 2>&1 &
server=$!
cleanup() {
  kill "$server" 2>/dev/null || true
  # The app and Sparkle's helpers, only those running from the test folder.
  ps -axo pid=,command= | awk -v dir="$target/" 'index($0, dir) && !/awk/ {print $1}' | xargs kill 2>/dev/null || true
  sleep 2
  lsappinfo list | grep -F "$target/" || echo "no leftover app entry"
  [[ "${KEEP:-0}" == 1 ]] || rm -rf "$target"
  defaults delete "$bundle" >/dev/null 2>&1 || true
}
trap cleanup EXIT
sleep 1

echo "==> Starting $(version) from $installed"
scripts/verify-launch.sh "$installed" --release --open
for _ in $(seq 20); do old_pid="$(app_pid)"; [[ -n "$old_pid" ]] && break; sleep 0.5; done
[[ -n "${old_pid:-}" ]] || { echo "FAIL: the old version did not start" >&2; exit 1; }
for _ in $(seq 180); do
  new_pid="$(app_pid)"
  if [[ "$(version)" == 0.9.1 && -n "$new_pid" && "$new_pid" != "$old_pid" ]]; then
    scripts/verify-launch.sh "$installed" --release
    spctl -a -vv "$installed"
    codesign -dvv "$installed/Contents/Frameworks/Sparkle.framework" 2>&1 | grep TeamIdentifier
    cat "$work/server.log"
    echo "OK: updated itself 0.9.0 -> $(version) and relaunched (pid $old_pid -> $new_pid)"
    exit 0
  fi
  sleep 1
done
cat "$work/server.log" >&2
echo "FAIL: still version $(version), pid $(app_pid) (started as $old_pid)" >&2
exit 1
