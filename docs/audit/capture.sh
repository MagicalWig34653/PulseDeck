#!/usr/bin/env bash
# HIG audit captures (evidence branch only, never merged). Usage: capture.sh <app> <outdir>
APP="$1"; OUT="$2"; mkdir -p "$OUT"
with_timeout() { perl -e 'alarm 20; exec @ARGV' "$@"; }
ui() { with_timeout osascript -e "tell application \"System Events\" to $1" 2>&1 | head -3; }
set_dark_mode() {
  if [[ "$1" == dark ]]; then defaults write -g AppleInterfaceStyle Dark; v=true
  else defaults delete -g AppleInterfaceStyle 2>/dev/null || true; v=false; fi
  ui "tell appearance preferences to set dark mode to $v"
}
launch() { # args: preferences passed to the app
  defaults delete de.linolaske.PulseDeck >/dev/null 2>&1 || true
  open -n "$APP" --args -ApplePersistenceIgnoreState YES "$@"
}
quit_app() { pkill -x PulseDeck || true; sleep 3; }
activate() { with_timeout osascript -e 'tell application "PulseDeck" to activate' || true; sleep 2; }
shot() { swift scripts/capture-window.swift PulseDeck "$OUT/$1.png" "${2:-600}" "${3:-2000}" || echo "MISSING $1"; }
# page <name> <mode> <wait> <size|-> <prefs...>
page() {
  local name="$1" mode="$2" wait="$3" size="$4"; shift 4
  set_dark_mode "$mode"
  launch "$@"; sleep 4
  if [[ "$size" != - ]]; then
    activate
    ui "tell process \"PulseDeck\" to set position of window 1 to {0, 30}"
    ui "tell process \"PulseDeck\" to set size of window 1 to {${size%x*}, ${size#*x}}"
  fi
  sleep "$wait"; activate; shot "$name-$mode"; quit_app
}
P=(-navigationPresentation topBar)
S=(-navigationPresentation sidebar)
for mode in light dark; do
  page cpu $mode 25 - "${P[@]}" -initialCategory cpu
  page cpu-cores $mode 25 - "${P[@]}" -initialCategory cpu -cpuChartMode logicalProcessors
  page cpu-bottom $mode 15 - "${P[@]}" -initialCategory cpu -initialScrollAnchor bottom
  page memory $mode 20 - "${P[@]}" -initialCategory memory
  page memory-bottom $mode 20 - "${P[@]}" -initialCategory memory -memoryProcessPie YES -initialScrollAnchor bottom
  page disks $mode 20 - "${P[@]}" -initialCategory disks
  page disks-bottom $mode 20 - "${P[@]}" -initialCategory disks -initialScrollAnchor bottom
  page network $mode 20 - "${P[@]}" -initialCategory network
  page network-bottom $mode 15 - "${P[@]}" -initialCategory network -initialScrollAnchor bottom
  page gpu $mode 15 - "${P[@]}" -initialCategory gpu
  page energy $mode 15 - "${P[@]}" -initialCategory energy
  page thermals $mode 15 - "${P[@]}" -initialCategory thermals
  page processes $mode 15 - "${P[@]}" -initialSection processes
  page containers $mode 12 - "${P[@]}" -initialSection containers
  page usb $mode 12 - "${P[@]}" -initialSection usb
  page machines $mode 15 - "${P[@]}" -initialSection machines
  page traffic $mode 25 - "${P[@]}" -initialSection traffic
  page sidebar-cpu $mode 15 - "${S[@]}" -initialCategory cpu
  page sidebar-processes $mode 12 - "${S[@]}" -initialSection processes
  page sidebar-machines $mode 12 - "${S[@]}" -initialSection machines
  page loading-cpu $mode 0 - "${P[@]}" -initialCategory cpu
  page loading-processes $mode 0 - "${P[@]}" -initialSection processes
done
# Smallest allowed window (the app clamps to its 720x460 minimum) and a large one.
for c in cpu memory disks network energy thermals; do
  page min-$c light 8 400x300 "${P[@]}" -initialCategory $c
done
for s in processes containers usb machines traffic; do
  page min-$s light 8 400x300 "${P[@]}" -initialSection $s
done
page min-sidebar-traffic light 8 400x300 "${S[@]}" -initialSection traffic
page min-sidebar-cpu dark 8 400x300 "${S[@]}" -initialCategory cpu
for c in cpu processes traffic; do
  if [[ $c == cpu ]]; then page large-$c light 15 1600x1000 "${P[@]}" -initialCategory $c
  else page large-$c light 15 1600x1000 "${P[@]}" -initialSection $c; fi
done
# Settings window, every tab.
for mode in light dark; do
  set_dark_mode $mode
  launch "${P[@]}"; sleep 6; activate
  ui 'keystroke "," using command down'; sleep 3
  shot "settings-general-$mode" 300 560
  for tab in Navigation Sidebar "Menu Bar" Updates; do
    ui "tell process \"PulseDeck\" to click button \"$tab\" of toolbar 1 of window 1"; sleep 3
    shot "settings-$(echo "$tab" | tr 'A-Z ' 'a-z-')-$mode" 300 560
  done
  quit_app
done
# Keyboard: menus of the app, search field, Cmd-F.
set_dark_mode light
launch "${P[@]}" -initialSection processes; sleep 8; activate
ui 'tell process "PulseDeck" to get name of every menu bar item of menu bar 1' > "$OUT/menus.txt"
for m in PulseDeck File Edit View Window Help; do
  echo "== $m" >> "$OUT/menus.txt"
  ui "tell process \"PulseDeck\" to get name of every menu item of menu 1 of menu bar item \"$m\" of menu bar 1" >> "$OUT/menus.txt"
done
ui 'keystroke "f" using command down'; ui 'keystroke "zzzz"'; sleep 4; shot processes-search-empty-light
quit_app
# Menu bar panel.
for mode in light dark; do
  set_dark_mode $mode
  defaults delete de.linolaske.PulseDeck >/dev/null 2>&1 || true
  defaults write de.linolaske.PulseDeck showMainWindowAtLaunch -bool NO
  open -n "$APP" --args -menuBarMetric cpu
  sleep 20
  ui 'tell process "PulseDeck" to click menu bar item 1 of menu bar 2'; sleep 4
  swift scripts/capture-window.swift PulseDeck "$OUT/menubar-$mode.png" 300 420 any-layer || echo "MISSING menubar-$mode"
  quit_app
done
set_dark_mode light
ls "$OUT"
