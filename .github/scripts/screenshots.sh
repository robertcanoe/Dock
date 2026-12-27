#!/bin/bash
# Abre la app en el simulador y captura cada pantalla en claro y en oscuro. Usa el modo demo, salvo
# en las capturas del primer arranque.
# Uso: screenshots.sh <ruta de Dock.app> <carpeta de salida> [nombre del simulador ...]
set -euo pipefail

app="$1"; output="$2"; shift 2
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
captures=(library list nearby updates search settings add
  detail.iPhone detail.iPad detail.corosWatch detail.computer
  first-run first-run-nearby)

device="$("$(dirname "$0")/pick-simulator.py" "$@")"
mkdir -p "$output"
xcrun simctl bootstatus "$device" -b
xcrun simctl status_bar "$device" override --time 9:41 --dataNetwork wifi --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$device" "$app"

for appearance in light dark; do
  xcrun simctl ui "$device" appearance "$appearance"
  for capture in "${captures[@]}"; do
    case "$capture" in
      list) arguments=(-screen library -libraryLayout list) ;;
      first-run) arguments=(-screen library -demoMode NO) ;;
      first-run-nearby) arguments=(-screen nearby -demoMode NO) ;;
      *) arguments=(-screen "$capture") ;;
    esac
    xcrun simctl launch --terminate-running-process "$device" "$bundle_id" \
      "${arguments[@]}" -AppleLanguages '(es)' -AppleLocale es_ES
    sleep 4
    xcrun simctl io "$device" screenshot "$output/$capture-$appearance.png"
  done
done
