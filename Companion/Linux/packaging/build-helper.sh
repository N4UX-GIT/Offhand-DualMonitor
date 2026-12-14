#!/bin/sh
# build/offhand-frame.exe: the frame helper that runs inside WoW's Wine install (helper/offhand-frame.c).
# Needs the MinGW-w64 cross compiler: gcc-mingw-w64-x86-64 (Debian/Ubuntu), mingw64-gcc (Fedora),
# mingw64-cross-gcc (openSUSE), mingw-w64-gcc (Arch). Without it the packages are built without the helper.
set -eu
cd "$(dirname "$0")/.."
CC=""
for c in x86_64-w64-mingw32-gcc x86_64-w64-mingw32-gcc-win32; do
    if command -v "$c" >/dev/null 2>&1; then CC=$c; break; fi
done
if [ -z "$CC" ]; then
    echo "build-helper: no MinGW-w64 compiler, so the frame helper isn't included" >&2
    exit 0
fi
mkdir -p build
"$CC" -O2 -s -municode -mwindows -static -Wall -Wextra -o build/offhand-frame.exe helper/offhand-frame.c
echo build/offhand-frame.exe
