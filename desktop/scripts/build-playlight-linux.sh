#!/bin/bash
# Builds Playlight-linux-x86_64.AppImage. Run from the desktop/ folder.
# LINUXDEPLOY_DIR must hold linuxdeploy and linuxdeploy-plugin-qt AppImages.
set -euo pipefail

SOURCE=$PWD
BUILD=$SOURCE/build/linux
APPDIR=$SOURCE/build/AppDir
OUT=$SOURCE/build/out
rm -rf "$BUILD" "$APPDIR" "$OUT"
mkdir -p "$BUILD" "$APPDIR" "$OUT"

cd "$BUILD"
# Wayland and DRM stay off so the AppImage runs on the host's own graphics libraries
qmake6 "$SOURCE/moonlight-qt.pro" CONFIG+=disable-wayland CONFIG+=disable-libdrm PREFIX="$APPDIR/usr" DEFINES+=APP_IMAGE
make -j"$(nproc)" release
make install

export QML_SOURCES_PATHS=$SOURCE/app/gui
export QMAKE=/usr/bin/qmake6
export APPIMAGE_EXTRACT_AND_RUN=1
export PATH=$LINUXDEPLOY_DIR:$PATH

cd "$OUT"
LDAI_OUTPUT=Playlight-linux-x86_64.AppImage OUTPUT=Playlight-linux-x86_64.AppImage \
"$LINUXDEPLOY_DIR/linuxdeploy-x86_64.AppImage" --appdir "$APPDIR" \
  --desktop-file "$APPDIR/usr/share/applications/playlight.desktop" \
  --plugin qt \
  --exclude-library='libva.so*' \
  --exclude-library='libva-drm.so*' \
  --exclude-library='libva-x11.so*' \
  --output appimage
ls -la "$OUT"
