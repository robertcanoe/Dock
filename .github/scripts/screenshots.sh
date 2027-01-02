#!/bin/bash
# Abre la app en el simulador y captura cada pantalla en claro, en oscuro y con letra grande. Usa el
# modo demo, salvo en las capturas del primer arranque.
# Uso: screenshots.sh <ruta de Dock.app> <carpeta de salida> "<light|dark|large-text ...>" [simulador ...]
set -euo pipefail

app="$1"; output="$2"; styles="$3"; shift 3
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
device="$("$(dirname "$0")/pick-simulator.py" "$@")"

# Una pantalla sin nada pintado ocupa mucho menos que cualquiera de la app.
blank_size=500000
failed=0

# Tamaño y huella de los píxeles de un PNG, sin contar sus metadatos.
fingerprint() {
  python3 - "$1" <<'PY'
import hashlib
import struct
import sys

with open(sys.argv[1], "rb") as file:
    data = file.read()
size, digest, offset = 0, hashlib.md5(), 8
while offset < len(data):
    length, kind = struct.unpack(">I4s", data[offset : offset + 8])
    if kind == b"IDAT":
        size += length
        digest.update(data[offset + 8 : offset + 8 + length])
    offset += length + 12
print(size, digest.hexdigest())
PY
}

# Repite la captura hasta que salen tres iguales seguidas: un simulador lento puede tardar en pintar la
# app o en abrir una ficha. En la búsqueda parpadea el cursor, por eso hay un máximo de intentos. Los que
# salen en blanco no cuentan durante el primer minuto y medio.
snapshot() {
  local file="$1" size current previous="" equal=1 attempts=0 deadline=$((SECONDS + 90))
  while [ "$attempts" -lt 12 ]; do
    sleep 1
    xcrun simctl io "$device" screenshot "$file" 2> /dev/null
    read -r size current < <(fingerprint "$file")
    if [ "$current" = "$previous" ]; then equal=$((equal + 1)); else equal=1; fi
    previous="$current"
    if [ "$size" -gt "$blank_size" ] || [ "$SECONDS" -ge "$deadline" ]; then attempts=$((attempts + 1)); fi
    if [ "$size" -gt "$blank_size" ] && [ "$equal" -ge 3 ]; then return; fi
  done
  if [ "$size" -le "$blank_size" ]; then
    echo "::error::La app se queda en blanco en $(basename "$file" .png)"
    failed=1
  fi
}

# capture <pantalla> <sufijo del fichero>
capture() {
  local arguments
  case "$1" in
    list) arguments=(-screen library -libraryLayout list) ;;
    first-run) arguments=(-screen library -demoMode NO) ;;
    # El baño de la casa inventada.
    detail.vacuum-rooms) arguments=(-screen detail.vacuum -rooms 3) ;;
    # Ajustes no cabe entero: se baja hasta la sección que interesa.
    settings.starlink) arguments=(-screen settings -row starlink) ;;
    first-run-settings.starlink) arguments=(-screen settings -row starlink -demoMode NO) ;;
    first-run-*) arguments=(-screen "${1#first-run-}" -demoMode NO) ;;
    # Una pantalla larga, desde más abajo: «detail.starlink.45» empieza en el 45 %.
    *.[0-9][0-9]) arguments=(-screen "${1%.*}" -scroll "0.${1##*.}") ;;
    *) arguments=(-screen "$1") ;;
  esac
  xcrun simctl launch --terminate-running-process "$device" "$bundle_id" \
    "${arguments[@]}" -AppleLanguages '(es)' -AppleLocale es_ES
  snapshot "$output/$1-$2.png"
}

mkdir -p "$output"
xcrun simctl bootstatus "$device" -b
xcrun simctl status_bar "$device" override --time 9:41 --dataNetwork wifi --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$device" "$app"
# Sin esto, la primera vez que sale el teclado lo tapa un tutorial.
xcrun simctl spawn "$device" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl spawn "$device" defaults write com.apple.Preferences DidShowContinuousPathIntroduction -bool true

for style in $styles; do
  screens="library list home home.99 nearby updates search settings settings.starlink add
    detail.iPhone detail.iPad detail.corosWatch detail.computer
    detail.light detail.airConditioner detail.doorbell detail.vacuum detail.vacuum-rooms
    detail.starlink detail.starlink.42 detail.starlink.99
    first-run first-run-home first-run-nearby first-run-settings first-run-settings.starlink"
  if [ "$style" = large-text ]; then
    xcrun simctl ui "$device" appearance light
    xcrun simctl ui "$device" content_size accessibility-large
    screens="library home nearby updates settings detail.corosWatch detail.light detail.airConditioner detail.vacuum detail.vacuum-rooms
      detail.starlink detail.starlink.42"
  else
    xcrun simctl ui "$device" appearance "$style"
  fi
  for screen in $screens; do
    capture "$screen" "$style"
  done
done

exit "$failed"
