#!/bin/sh
# dist/offhand-companion_<version>_all.deb, for Debian 12+ and everything built on it
# (Ubuntu 22.04+, Linux Mint, Pop!_OS, Zorin, elementary, MX, Kali...). Needs dpkg-deb.
set -eu
cd "$(dirname "$0")/.."
packaging/build-helper.sh >/dev/null
VERSION=$(packaging/version.sh)
ROOT=$(mktemp -d)
trap 'rm -rf "$ROOT"' EXIT
packaging/install-files.sh "$ROOT"
# Debian keeps the license in the doc folder as "copyright"
mv "$ROOT/usr/share/licenses/offhand-companion/NOTICE" "$ROOT/usr/share/doc/offhand-companion/copyright"
rm -r "$ROOT/usr/share/licenses"
mkdir -p "$ROOT/DEBIAN"
cat > "$ROOT/DEBIAN/control" <<CONTROL
Package: offhand-companion
Version: $VERSION
Section: games
Priority: optional
Architecture: all
Depends: python3 (>= 3.9), python3-gi, python3-gi-cairo, gir1.2-gtk-4.0, python3-xlib, x11-xserver-utils, x11-utils, xdotool
Recommends: wmctrl, libglib2.0-bin
Maintainer: Abysmal Kabal <abysmal.kabal@users.noreply.github.com>
Description: Offhand Companion for Linux
 Spans World of Warcraft (in Wine or Proton) over two displays and writes
 the Offhand addon's display layout. Offhand and the Offhand Companion are
 designed and made by N4UX.
CONTROL
mkdir -p dist
OUT="dist/offhand-companion_${VERSION}_all.deb"
dpkg-deb --root-owner-group --build "$ROOT" "$OUT" >/dev/null
echo "$OUT"
