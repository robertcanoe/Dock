#!/bin/bash
# Compila Dock en Release para iPhone, sin firmar, y la empaqueta en un .ipa. Para instalarlo hay que
# firmarlo con un Apple ID: lo hacen herramientas como Impactor o iloader.
# Uso: build-ipa.sh <fichero .ipa> [número de compilación]
set -euo pipefail

output="$PWD/$1"
derived_data=build/DerivedData

xcodebuild build \
  -project Dock.xcodeproj -scheme Dock -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$derived_data" \
  CODE_SIGNING_ALLOWED=NO CURRENT_PROJECT_VERSION="${2:-1}"

# Un .ipa es un zip con la app dentro de la carpeta Payload.
staging="$(mktemp -d)"
mkdir "$staging/Payload"
cp -R "$derived_data/Build/Products/Release-iphoneos/Dock.app" "$staging/Payload/"
rm -f "$output"
(cd "$staging" && zip -qry "$output" Payload)
ls -lh "$output"
