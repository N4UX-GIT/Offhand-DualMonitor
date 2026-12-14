#!/bin/sh
# dist/offhand-companion-<version>.tar.gz: the per-user install (install.sh inside), for any distribution.
set -eu
cd "$(dirname "$0")/.."
packaging/build-helper.sh >/dev/null
VERSION=$(packaging/version.sh)
NAME="offhand-companion-$VERSION"
ROOT=$(mktemp -d)
trap 'rm -rf "$ROOT"' EXIT
mkdir -p "$ROOT/$NAME/offhand_companion" "$ROOT/$NAME/packaging" "$ROOT/$NAME/docs"
cp offhand_companion/*.py "$ROOT/$NAME/offhand_companion/"
cp packaging/offhand-companion.png packaging/offhand-companion.desktop "$ROOT/$NAME/packaging/"
cp packaging/install-user.sh "$ROOT/$NAME/install.sh"
cp README.md NOTICE "$ROOT/$NAME/"
[ -f build/offhand-frame.exe ] && cp build/offhand-frame.exe "$ROOT/$NAME/"
cp docs/GETTING_STARTED.md "$ROOT/$NAME/docs/"
mkdir -p dist
tar -C "$ROOT" --owner=0 --group=0 -czf "dist/$NAME.tar.gz" "$NAME"
echo "dist/$NAME.tar.gz"
