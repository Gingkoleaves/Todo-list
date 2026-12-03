#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
VERSION=${LIUBAI_VERSION:-1.0.1}
mkdir -p dist
TARGET=${CARGO_TARGET_DIR:-target}
STAGE=$(mktemp -d /tmp/liubai-package.XXXXXX)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/DEBIAN" "$STAGE/usr/bin" "$STAGE/usr/share/applications" "$STAGE/usr/share/icons/hicolor/scalable/apps" "$STAGE/usr/share/doc/liubai"
install -m755 "$TARGET/release/liubai" "$STAGE/usr/bin/liubai"
install -m644 packaging/liubai.desktop "$STAGE/usr/share/applications/liubai.desktop"
install -m644 packaging/liubai.svg "$STAGE/usr/share/icons/hicolor/scalable/apps/liubai.svg"
install -m644 LICENSE "$STAGE/usr/share/doc/liubai/copyright"
install -m644 RELEASE.md "$STAGE/usr/share/doc/liubai/README.md"
cat > "$STAGE/DEBIAN/control" <<EOF
Package: liubai
Version: $VERSION
Section: utils
Priority: optional
Architecture: amd64
Maintainer: Gingkoleaves <17778161161@163.com>
Depends: libc6 (>= 2.39), libgcc-s1, libgtk-3-0, libayatana-appindicator3-1, libxdo3, libx11-6, libxkbcommon0, libxkbcommon-x11-0, libwayland-client0, libegl1, libgl1
Recommends: fonts-noto-cjk
Description: Transparent grouped desktop diary
 Native Rust desktop application with encrypted local storage.
EOF
chmod 755 "$STAGE/DEBIAN"
dpkg-deb --root-owner-group --build "$STAGE" "dist/Liubai-$VERSION-linux-amd64.deb"
tar -czf "dist/Liubai-$VERSION-linux-x64.tar.gz" -C "$STAGE/usr" bin/liubai share/applications/liubai.desktop share/icons/hicolor/scalable/apps/liubai.svg share/doc/liubai/README.md share/doc/liubai/copyright
