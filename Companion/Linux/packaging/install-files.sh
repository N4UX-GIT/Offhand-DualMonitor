#!/bin/sh
# Puts the app's files under DESTDIR (/usr/...). Every package (.deb, .rpm, Arch) is built from this.
set -eu
DEST=${1:?usage: install-files.sh DESTDIR}
cd "$(dirname "$0")/.."
install -d "$DEST/usr/bin" "$DEST/usr/lib/offhand-companion/offhand_companion" \
           "$DEST/usr/share/applications" "$DEST/usr/share/icons/hicolor/256x256/apps" \
           "$DEST/usr/share/doc/offhand-companion" "$DEST/usr/share/licenses/offhand-companion"
install -m 644 offhand_companion/*.py "$DEST/usr/lib/offhand-companion/offhand_companion/"
install -m 755 packaging/offhand-companion "$DEST/usr/bin/offhand-companion"
install -m 644 packaging/offhand-companion.desktop "$DEST/usr/share/applications/"
install -m 644 packaging/offhand-companion.png "$DEST/usr/share/icons/hicolor/256x256/apps/offhand-companion.png"
install -m 644 README.md "$DEST/usr/share/doc/offhand-companion/README.md"
install -m 644 docs/GETTING_STARTED.md "$DEST/usr/share/doc/offhand-companion/GETTING_STARTED.md"
install -m 644 NOTICE "$DEST/usr/share/licenses/offhand-companion/NOTICE"
# The frame helper (a Windows program, run by Wine inside WoW's Wine install), when it was built
if [ -f build/offhand-frame.exe ]; then
    install -m 644 build/offhand-frame.exe "$DEST/usr/lib/offhand-companion/offhand-frame.exe"
fi
