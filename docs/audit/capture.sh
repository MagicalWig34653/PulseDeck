#!/usr/bin/env bash
# Second round: smallest window and inspector. Usage: capture.sh <app> <unused> <outdir>
APP="$1"; OUT="$3"; mkdir -p "$OUT"
with_timeout() { perl -e 'alarm 20; exec @ARGV' "$@"; }
ui() { with_timeout osascript -e "tell application \"System Events\" to $1" 2>&1; }
page() { # name mode size prefs...
  local name="$1" mode="$2" size="$3"; shift 3
  if [[ $mode == dark ]]; then defaults write -g AppleInterfaceStyle Dark; v=true
  else defaults delete -g AppleInterfaceStyle 2>/dev/null || true; v=false; fi
  ui "tell appearance preferences to set dark mode to $v"
  defaults delete de.linolaske.PulseDeck >/dev/null 2>&1 || true
  open -n "$APP" --args -ApplePersistenceIgnoreState YES "$@"; sleep 4
  with_timeout osascript -e 'tell application "PulseDeck" to activate' || true; sleep 1
  if [[ $size == min ]]; then
    ui 'tell process "PulseDeck" to set position of window 1 to {0, 30}'
    ui 'tell process "PulseDeck" to set size of window 1 to {400, 300}'
  fi
  sleep 12; with_timeout osascript -e 'tell application "PulseDeck" to activate' || true; sleep 1
  swift scripts/capture-window.swift PulseDeck "$OUT/$name-$mode.png" 600 2000 || echo "MISSING $name"
  pkill -x PulseDeck; sleep 3
}
S=(-navigationPresentation sidebar); T=(-navigationPresentation topBar)
L=(-initialSection machines -auditVMList YES)
for mode in light dark; do
  page min-sidebar-machines-list $mode min "${S[@]}" "${L[@]}"
  page min-sidebar-machines-inspector $mode min "${S[@]}" "${L[@]}" -auditVMInspector YES
  page machines-inspector-facts $mode - "${T[@]}" "${L[@]}" -auditVMInspector YES -auditBottom YES
  page min-sidebar-usb $mode min "${S[@]}" -initialSection usb
  page min-sidebar-traffic $mode min "${S[@]}" -initialSection traffic
  page min-sidebar-traffic-inspector $mode min "${S[@]}" -initialSection traffic -auditInspectorLate YES
  page vm-editor $mode - "${T[@]}" -initialSection machines -auditVMEditor YES
done
