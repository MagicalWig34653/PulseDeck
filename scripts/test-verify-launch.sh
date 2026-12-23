#!/usr/bin/env bash
# Test for verify-launch.sh with tiny fake app bundles (macOS, needs only the command line tools).
# Covers the crash of 2026-12-22: hardened runtime plus an embedded library of another team.
# Usage: scripts/test-verify-launch.sh
set -euo pipefail
check="$(cd "$(dirname "$0")" && pwd)/verify-launch.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

printf 'int lib(void) { return 0; }\n' > "$work/lib.c"
# The fake app records every start, so the test can tell whether the check launched it.
cat > "$work/main.c" <<'C'
#include <stdio.h>
#include <string.h>
int lib(void);
int main(int argc, char **argv) {
    char path[4096];
    snprintf(path, sizeof path, "%s.started", argv[0]);
    FILE *f = fopen(path, "w");
    if (f) fclose(f);
    return lib() + !(argc > 1 && strcmp(argv[1], "--launch-check") == 0);
}
C

make_app() { # <name> <codesign options…>
    local app="$work/$1.app"
    shift
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks"
    clang -dynamiclib "$work/lib.c" -o "$app/Contents/Frameworks/libfake.dylib" -install_name @rpath/libfake.dylib
    clang "$work/main.c" "$app/Contents/Frameworks/libfake.dylib" -o "$app/Contents/MacOS/Fake" \
        -rpath @executable_path/../Frameworks
    cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Fake</string>
<key>CFBundleIdentifier</key><string>example.verify-launch.fake</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
P
    codesign --force --sign - "$app/Contents/Frameworks/libfake.dylib" 2>/dev/null
    codesign --force --sign - "$@" "$app" 2>/dev/null
}

failed=0
expect() { # <label> <expected exit: ok|red> <launched: yes|no> <app> [options…]
    local label="$1" want="$2" launched="$3" app="$work/$4.app" got=ok did=no
    shift 4
    rm -f "$app/Contents/MacOS/Fake.started"
    "$check" "$app" "$@" > "$work/out" 2>&1 || got=red
    [[ -e "$app/Contents/MacOS/Fake.started" ]] && did=yes
    if [[ $got == "$want" && $did == "$launched" ]]; then
        echo "ok   $label"
    else
        echo "FAIL $label: got $got/launched=$did, want $want/launched=$launched"
        cat "$work/out"
        failed=1
    fi
}

make_app plain
make_app hardened --options runtime
expect "consistent ad-hoc build starts" ok yes plain
expect "hardened runtime with foreign team is red and never launched" red no hardened
expect "release mode rejects an ad-hoc build" red no plain --release

make_app broken
echo x >> "$work/broken.app/Contents/Frameworks/libfake.dylib"
expect "broken signature is red and never launched" red no broken
exit $failed
