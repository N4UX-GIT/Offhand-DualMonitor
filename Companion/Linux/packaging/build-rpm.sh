#!/bin/sh
# dist/offhand-companion-<version>-1.<dist>.noarch.rpm. Run on the distro it's for (Fedora or openSUSE):
# the package names it depends on are picked when it's built. Needs rpmbuild (rpm-build).
set -eu
cd "$(dirname "$0")/.."
packaging/build-helper.sh >/dev/null
TOP=$(mktemp -d)
trap 'rm -rf "$TOP"' EXIT
rpmbuild -bb packaging/rpm/offhand-companion.spec \
  --define "_topdir $TOP" --define "app_version $(packaging/version.sh)" --define "src_dir $(pwd)" >/dev/null
mkdir -p dist
cp "$TOP"/RPMS/noarch/*.rpm dist/
ls dist/*.rpm
