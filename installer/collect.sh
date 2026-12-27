#!/bin/sh
# Rassemble les fichiers d'installation déjà construits et leurs empreintes.
# Usage : sh installer/collect.sh <dossier de sortie>
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?dossier de sortie manquant}
mkdir -p "$out"
copy() { [ -f "$1" ] && cp "$1" "$out/$2" && echo "ajouté : $2" || echo "absent : $2"; }
b="$root/app/build"
copy "$b/app/outputs/flutter-apk/app-release.apk" KALIX-android.apk
copy "$b/KALIX_1.0.0.dmg" KALIX-mac.dmg
if [ -d "$b/web" ]; then (cd "$b/web" && zip -qr "$out/KALIX-web.zip" .) && echo "ajouté : KALIX-web.zip"; fi
for f in "$b"/*.deb "$b"/*.rpm "$b"/*.exe; do [ -f "$f" ] && copy "$f" "$(basename "$f")"; done
(cd "$out" && rm -f SHA256SUMS.txt && shasum -a 256 KALIX* kalix* 2>/dev/null > SHA256SUMS.txt || true)
sh "$root/installer/download_page.sh" "$out"
