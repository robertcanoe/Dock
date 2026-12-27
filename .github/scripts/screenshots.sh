#!/bin/bash
# Abre la app en el simulador y captura cada pantalla en claro, en oscuro y con letra grande. Usa el
# modo demo, salvo en las capturas del primer arranque.
# Uso: screenshots.sh <ruta de Dock.app> <carpeta de salida> "<light|dark|large-text ...>" [simulador ...]
set -euo pipefail

app="$1"; output="$2"; styles="$3"; shift 3
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
device="$("$(dirname "$0")/pick-simulator.py" "$@")"

# capture <pantalla> <sufijo del fichero>
capture() {
  local arguments
  case "$1" in
    list) arguments=(-screen library -libraryLayout list) ;;
    first-run) arguments=(-screen library -demoMode NO) ;;
    first-run-nearby) arguments=(-screen nearby -demoMode NO) ;;
    *) arguments=(-screen "$1") ;;
  esac
  xcrun simctl launch --terminate-running-process "$device" "$bundle_id" \
    "${arguments[@]}" -AppleLanguages '(es)' -AppleLocale es_ES
  sleep 4
  xcrun simctl io "$device" screenshot "$output/$1-$2.png"
}

mkdir -p "$output"
xcrun simctl bootstatus "$device" -b
xcrun simctl status_bar "$device" override --time 9:41 --dataNetwork wifi --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$device" "$app"

for style in $styles; do
  screens="library list nearby updates search settings add
    detail.iPhone detail.iPad detail.corosWatch detail.computer first-run first-run-nearby"
  if [ "$style" = large-text ]; then
    xcrun simctl ui "$device" appearance light
    xcrun simctl ui "$device" content_size accessibility-large
    screens="library nearby updates detail.corosWatch"
  else
    xcrun simctl ui "$device" appearance "$style"
  fi
  for screen in $screens; do
    capture "$screen" "$style"
  done
done
