#!/bin/sh
# Construit le paquet .rpm à partir d'un « flutter build linux --release ».
# Usage (sous Linux, depuis app/) : sh ../installer/linux/build_rpm.sh [dossier de sortie]
# Le dossier de préparation reste dans /tmp : le script n'efface rien.
set -eu
case "$(uname -m)" in x86_64) FARCH=x64 ;; aarch64) FARCH=arm64 ;; *) echo "Architecture non prise en charge" >&2; exit 1 ;; esac
BUNDLE="build/linux/$FARCH/release/bundle"
[ -x "$BUNDLE/kalix" ] || { echo "Lance d'abord : flutter build linux --release" >&2; exit 1; }
OUT=$(mkdir -p "${1:-build}" && cd "${1:-build}" && pwd)
VERSION=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)
TOP=$(mktemp -d /tmp/kalix-rpm.XXXXXX)
SRC="$TOP/kalix-$VERSION"
mkdir -p "$SRC" "$TOP/SOURCES" "$TOP/SPECS"
cp -R "$BUNDLE/." "$SRC/"
cp -R linux/runner/icons "$SRC/icons"
cp linux/kalix.desktop linux/data/fr.kalix.kalix.gschema.xml "$SRC/"
tar -czf "$TOP/SOURCES/kalix-$VERSION.tar.gz" -C "$TOP" "kalix-$VERSION"
sed "s/^Version:.*/Version:        $VERSION/" linux/metadata/rpm/kalix.spec > "$TOP/SPECS/kalix.spec"
rpmbuild --define "_topdir $TOP" --define "_libdir /usr/lib64" -bb "$TOP/SPECS/kalix.spec"
cp "$TOP"/RPMS/*/*.rpm "$OUT/"
