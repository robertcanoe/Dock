#!/bin/bash
# Publica un .ipa como versión descargable del repositorio. La etiqueta sale de la versión y la
# compilación que lleva dentro la app, las mismas que se ven en sus Ajustes.
# Uso: publish-ipa.sh <fichero .ipa>
set -euo pipefail

ipa="$1"
read -r version build < <(unzip -p "$ipa" Payload/Dock.app/Info.plist | python3 -c '
import plistlib
import sys

info = plistlib.loads(sys.stdin.buffer.read())
print(info["CFBundleShortVersionString"], info["CFBundleVersion"])
')

gh release create "v$version-$build" "$ipa" \
  --target "$GITHUB_SHA" \
  --title "Dock $version ($build)" \
  --notes "**Dock.ipa** está sin firmar: no se instala tocándolo. En el [README](https://github.com/$GITHUB_REPOSITORY#instalaci%C3%B3n-sin-mac) tienes cómo firmarlo con tu Apple ID e instalarlo desde Linux o Windows.

SHA-256: \`$(sha256sum "$ipa" | cut -d ' ' -f 1)\`"
