#!/bin/sh
# Compile KALIX Web et prépare le projet Worker (deploy/web-worker/public). Aucune ressource n'est chargée depuis Google.
set -e
cd "$(dirname "$0")/.."
flutter pub get
dart run sqflite_common_ffi_web:setup   # copie sqlite3.wasm et sqflite_sw.js dans web/ (fichiers générés, hors Git)
flutter build web --release --no-web-resources-cdn
rm -rf ../deploy/web-worker/public && mkdir -p ../deploy/web-worker/public
cp -R build/web/. ../deploy/web-worker/public/
echo "Prêt : deploy/web-worker (npx wrangler deploy)"
