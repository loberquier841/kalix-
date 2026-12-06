#!/usr/bin/env bash
# KALIX AppImage builder using linuxdeploy
set -euo pipefail

VERSION="1.0.0"
APPNAME="KALIX"
APPDIR="${APPNAME}-${VERSION}-x86_64"

echo "Building AppImage ${APPNAME} ${VERSION}..."

# Create appdir structure
mkdir -p "${APPDIR}/usr/bin" "${APPDIR}/usr/share/applications" "${APPDIR}/usr/share/icons/hicolor/512x512/apps"

# Copy binary and libraries
BUILD_DIR="${1:-build/linux/x64/release/bundle}"
if [ ! -f "${BUILD_DIR}/kalix" ]; then
  echo "Error: Binary not found at ${BUILD_DIR}/kalix"
  echo "Run 'flutter build linux --release' first"
  exit 1
fi

cp -r "${BUILD_DIR}/"* "${APPDIR}/usr/bin/"

# Install desktop file
cp kalix.desktop "${APPDIR}/usr/share/applications/fr.kalix.kalix.desktop"

# Install all hicolor icons
for size in 16 24 32 48 64 128 256 512; do
  mkdir -p "${APPDIR}/usr/share/icons/hicolor/${size}x${size}/apps"
  cp "linux/runner/icons/hicolor/${size}x${size}/apps/fr.kalix.kalix.png" \
    "${APPDIR}/usr/share/icons/hicolor/${size}x${size}/apps/fr.kalix.kalix.png"
done

# Install GSettings schema
mkdir -p "${APPDIR}/usr/share/glib-2.0/schemas"
cp "linux/data/fr.kalix.kalix.gschema.xml" "${APPDIR}/usr/share/glib-2.0/schemas/"

# Download linuxdeploy if not present
if [ ! -f linuxdeploy-x86_64.AppImage ]; then
  curl -L -o linuxdeploy-x86_64.AppImage \
    "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
  chmod +x linuxdeploy-x86_64.AppImage
fi

# Download appimagetool if not present
if [ ! -f appimagetool-x86_64.AppImage ]; then
  curl -L -o appimagetool-x86_64.AppImage \
    "https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage"
  chmod +x appimagetool-x86_64.AppImage
fi

# Use linuxdeploy to bundle dependencies
export APPDIR="${PWD}/${APPDIR}"
./linuxdeploy-x86_64.AppImage --appdir "${APPDIR}" \
  --executable "${APPDIR}/usr/bin/kalix" \
  --desktop-file "${APPDIR}/usr/share/applications/fr.kalix.kalix.desktop" \
  --icon-file "${APPDIR}/usr/share/icons/hicolor/512x512/apps/fr.kalix.kalix.png" \
  --output appimage

# The linuxdeploy AppImage output is in the current directory
mv "${APPNAME}"-*.AppImage "${APPNAME}-${VERSION}-x86_64.AppImage" 2>/dev/null || true

echo "Done: ${APPNAME}-${VERSION}-x86_64.AppImage"
echo "Note: Test with APPIMAGE_EXTRACT_AND_RUN=1 on systems without FUSE"