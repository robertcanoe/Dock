#!/bin/bash
# Abre la app en modo demo en el simulador y captura cada pantalla en claro y en oscuro.
# Uso: screenshots.sh <ruta de Dock.app> <carpeta de salida> [nombre del simulador ...]
set -euo pipefail

app="$1"; output="$2"; shift 2
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
screens=(library list nearby updates search settings add detail.iPhone detail.iPad detail.corosWatch detail.computer)

device="$("$(dirname "$0")/pick-simulator.py" "$@")"
mkdir -p "$output"
xcrun simctl bootstatus "$device" -b
xcrun simctl status_bar "$device" override --time 9:41 --dataNetwork wifi --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$device" "$app"

for appearance in light dark; do
  xcrun simctl ui "$device" appearance "$appearance"
  for screen in "${screens[@]}"; do
    layout=grid; [ "$screen" = list ] && layout=list
    xcrun simctl launch --terminate-running-process "$device" "$bundle_id" \
      -screen "$screen" -libraryLayout "$layout" -AppleLanguages '(es)' -AppleLocale es_ES
    sleep 4
    xcrun simctl io "$device" screenshot "$output/$screen-$appearance.png"
  done
done
