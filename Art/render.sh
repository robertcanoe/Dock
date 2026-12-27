#!/bin/bash
# Genera las imágenes de los dispositivos y el fondo, y las deja en el catálogo de recursos.
# Necesita uv, Node con Playwright y unos cinco minutos. Lee antes README.md.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build/tex build/final
[ -d build/venv ] || uv venv -q --python 3.13 build/venv
uv pip install -q --python build/venv/bin/python bpy==5.3.1 pillow
python=build/venv/bin/python

if [ ! -f build/inter.woff2 ]; then
  tar -xzf "$(cd build && npm pack -s @fontsource-variable/inter | sed 's#^#build/#')" -C build
  cp build/package/files/inter-latin-wght-normal.woff2 build/inter.woff2
fi

$python wallpapers.py
$python weave.py
node screens.js
$python waves.py light 1206
$python waves.py dark 1206

$python iphone.py 780 112 build/final/iphone.png
$python ipad.py 780 112 build/final/ipad-mini.png
$python ipad.py 780 112 build/final/ipad.png
$python watch.py 780 112 build/final/coros.png
for kind in laptop linux pc raspberry; do
  $python computers.py "$kind" 620 112 "build/final/$kind.png"
done

$python assets.py build ../Dock/Resources/Assets.xcassets
