#!/bin/bash
# Publica un .ipa como versión descargable del repositorio, con sus novedades de CHANGELOG.md. Cada número
# de versión se publica una sola vez: si ya existe, no hace nada.
# Uso: publish-ipa.sh <fichero .ipa>
set -euo pipefail

ipa="$1"
scripts="$(dirname "$0")"
version="$("$scripts/version.py")"
tag="v$version"

if gh release view "$tag" > /dev/null 2>&1; then
  echo "Dock $version ya está publicada"
  git fetch --quiet --depth 1 origin "refs/tags/$tag:refs/tags/$tag"
  if ! git diff --quiet "$tag" HEAD -- Dock Dock.xcodeproj; then
    echo "::warning::La app ha cambiado desde la $version. Para publicarla, sube MARKETING_VERSION y cuenta sus novedades en CHANGELOG.md"
  fi
  exit 0
fi

gh release create "$tag" "$ipa" \
  --target "$GITHUB_SHA" \
  --title "Dock $version" \
  --latest \
  --notes "$("$scripts/version.py" notes)

---

**Dock.ipa** está sin firmar: no se instala tocándolo. En la [guía de instalación](https://github.com/$GITHUB_REPOSITORY/blob/main/docs/instalacion.md) tienes cómo firmarlo con tu Apple ID e instalarlo desde Linux o Windows.

SHA-256: \`$(sha256sum "$ipa" | cut -d ' ' -f 1)\`"
