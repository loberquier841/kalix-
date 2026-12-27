#!/bin/sh
# Construit une image disque installable (non signée, non notarisée).
# Usage (sur Mac, depuis app/) : flutter build macos --release && sh ../installer/macos/build_dmg.sh
# Le dossier de préparation reste dans /tmp : le script n'efface rien.
set -eu
APP="build/macos/Build/Products/Release/KALIX.app"
[ -d "$APP" ] || APP=$(find build/macos/Build/Products/Release -maxdepth 1 -name '*.app' | head -1)
[ -d "$APP" ] || { echo "Lance d'abord : flutter build macos --release" >&2; exit 1; }
OUT=${1:-build}
VERSION=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)
STAGE=$(mktemp -d /tmp/kalix-dmg.XXXXXX)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir -p "$OUT"
hdiutil create -volname KALIX -srcfolder "$STAGE" -format UDZO -ov "$OUT/KALIX_${VERSION}.dmg"
