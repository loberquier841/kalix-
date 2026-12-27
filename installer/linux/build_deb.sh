#!/bin/sh
# Construit le paquet .deb à partir d'un « flutter build linux --release ».
# Usage (sous Linux, depuis app/) : sh ../installer/linux/build_deb.sh [dossier de sortie]
# Le dossier de préparation reste dans /tmp : le script n'efface rien.
set -eu
ARCH=$(dpkg --print-architecture)
case "$ARCH" in
  amd64) FARCH=x64 ;;
  arm64) FARCH=arm64 ;;
  *) echo "Architecture non prise en charge : $ARCH" >&2; exit 1 ;;
esac
BUNDLE="build/linux/$FARCH/release/bundle"
[ -x "$BUNDLE/kalix" ] || { echo "Lance d'abord : flutter build linux --release" >&2; exit 1; }
OUT=${1:-build}
VERSION=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)
TRIPLET=$(gcc -print-multiarch)
ROOT=$(mktemp -d /tmp/kalix-deb.XXXXXX)
chmod 755 "$ROOT"

mkdir -p "$ROOT/DEBIAN" "$ROOT/usr/lib/kalix" "$ROOT/usr/bin" "$ROOT/usr/share/applications"
cp -R "$BUNDLE/." "$ROOT/usr/lib/kalix/"
ln -s ../lib/kalix/kalix "$ROOT/usr/bin/kalix"
# L'application ouvre « libsqlite3.so », que seul le paquet de développement
# fournit : on pointe vers la bibliothèque d'exécution.
ln -s "/usr/lib/$TRIPLET/libsqlite3.so.0" "$ROOT/usr/lib/kalix/lib/libsqlite3.so"
cp linux/kalix.desktop "$ROOT/usr/share/applications/fr.kalix.kalix.desktop"
for dir in linux/runner/icons/hicolor/*; do
  size=$(basename "$dir")
  mkdir -p "$ROOT/usr/share/icons/hicolor/$size/apps"
  cp "$dir/apps/fr.kalix.kalix.png" "$ROOT/usr/share/icons/hicolor/$size/apps/"
done
sed -e "s/^Version:.*/Version: $VERSION/" -e "s/^Architecture:.*/Architecture: $ARCH/" \
    -e "s/^Depends:.*/&, libsqlite3-0, libjsoncpp25 | libjsoncpp26/" \
    linux/metadata/deb/control > "$ROOT/DEBIAN/control"
# Le fichier de contrôle doit finir par une fin de ligne, sans ligne vide.
echo >> "$ROOT/DEBIAN/control"
sed -i '/^$/d' "$ROOT/DEBIAN/control"
install -m 755 linux/metadata/deb/postinst linux/metadata/deb/postrm "$ROOT/DEBIAN/"

mkdir -p "$OUT"
dpkg-deb --root-owner-group --build "$ROOT" "$OUT/kalix_${VERSION}_${ARCH}.deb"
