#!/bin/sh
# dist/offhand-companion-<version>-1-any.pkg.tar.zst. Needs makepkg (base-devel); run as a normal user.
set -eu
cd "$(dirname "$0")/.."
packaging/build-helper.sh >/dev/null
VERSION=$(packaging/version.sh)
sed -i "s/^pkgver=.*/pkgver=$VERSION/" packaging/arch/PKGBUILD
cd packaging/arch
PKGDEST="$(pwd)/../../dist" makepkg -f --nodeps >/dev/null
ls ../../dist/*.pkg.tar.*
