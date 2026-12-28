#!/bin/bash
# Genera las imágenes de los dispositivos y el fondo, y las deja en el catálogo de recursos.
# Necesita uv, Node con Playwright y unos cinco minutos. Lee antes README.md.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build/tex build/final
[ -d build/venv ] || uv venv -q --python 3.13 build/venv
uv pip install -q --python build/venv/bin/python bpy==5.3.1 pillow fonttools brotli
python=build/venv/bin/python

font() { # paquete, fichero, nombre
  [ -f "build/$3.woff2" ] && return
  mkdir -p "build/fonts/$3"
  tar -xzf "build/$(cd build && npm pack -s "$1" | tail -1)" -C "build/fonts/$3"
  cp "build/fonts/$3/package/files/$2.woff2" "build/$3.woff2"
}
font @fontsource-variable/inter inter-latin-wght-normal inter
font @fontsource-variable/outfit outfit-latin-wght-normal outfit
font @fontsource/michroma michroma-latin-400-normal michroma

$python wallpapers.py
$python weave.py
node screens.js
node dial.js
$python waves.py light 1206
$python waves.py dark 1206

$python iphone.py 780 112 build/final/iphone.png
$python ipad.py 780 112 build/final/ipad-mini.png
$python ipad.py 780 112 build/final/ipad.png
$python watch.py 780 112 build/final/coros.png
for kind in laptop linux pc raspberry; do
  $python computers.py "$kind" 620 112 "build/final/$kind.png"
done
for kind in bulb-on bulb-off chime-on chime-off robot-on robot-off; do
  $python home.py "$kind" 620 112 "build/final/$kind.png"
done
for kind in air-on air-off; do
  $python home.py "$kind" 460 112 "build/final/$kind.png"
done
for kind in standard mini mini-mesh motorized; do
  $python starlink.py "$kind" 620 112 "build/final/starlink-$kind.png"
done

$python assets.py build ../Dock/Resources/Assets.xcassets
