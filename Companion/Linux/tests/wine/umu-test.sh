#!/bin/sh
# Finding WoW when it runs through UMU (Faugus Launcher, and other UMU launchers) under Proton: Proton names every
# window in the prefix after the Steam app (steam_app_default when, as with Faugus's Battle.net, there's no game
# ID), so a stand-in Battle.net and a stand-in WoW run in one ~/Faugus/<name> prefix, and the Companion must pick
# WoW's window and not Battle.net's. Needs umu-run (UMU_RUN), Xvfb, openbox, xdotool, xprop, python3-xlib and the
# MinGW-w64 compiler; UMU downloads the Steam Runtime and UMU-Proton on first use.
set -eu
cd "$(dirname "$0")/../.."
UMU_RUN=${UMU_RUN:-umu-run}
mkdir -p build
x86_64-w64-mingw32-gcc -O2 -municode -mwindows -o build/Wow.exe tests/wine/fake-wow.c
x86_64-w64-mingw32-gcc -O2 -municode -mwindows -DWOW_TITLE='L"Battle.net"' -o build/Battle.net.exe tests/wine/fake-wow.c

export WINEPREFIX="$HOME/Faugus/battlenet" DISPLAY=:96 PROTON_LOG=0
unset GAMEID   # like Faugus's Battle.net: UMU uses umu-default
Xvfb :96 -screen 0 1920x1080x24 >/dev/null 2>&1 & XV=$!
sleep 2
openbox >/dev/null 2>&1 & WM=$!
cleanup() { pkill -f 'Battle.net.exe|Wow.exe' 2>/dev/null || true; kill "$XV" "$WM" 2>/dev/null || true; }
trap cleanup EXIT

"$UMU_RUN" "$PWD/build/Battle.net.exe" 'C:\bn.txt' > build/umu-battlenet.log 2>&1 &
for _ in $(seq 600); do xdotool search --name '^Battle\.net$' >/dev/null 2>&1 && break; sleep 1; done
xdotool search --name '^Battle\.net$' >/dev/null || {
  echo "FAIL: the stand-in Battle.net never opened"; tail -60 build/umu-battlenet.log
  echo "--- windows:"; xdotool search --name . 2>/dev/null | while read -r w; do xprop -id "$w" WM_NAME WM_CLASS 2>/dev/null | tr '\n' ' '; echo; done | head -20
  echo "--- processes:"; ps -eo pid,args | grep -iE 'umu|proton|wine|pressure|bwrap|\.exe' | grep -v grep | head -20
  exit 1; }
PROTON_VERB=runinprefix "$UMU_RUN" "$PWD/build/Wow.exe" 'C:\wow.txt' > build/umu-wow.log 2>&1 &
for _ in $(seq 300); do xdotool search --name '^World of Warcraft$' >/dev/null 2>&1 && break; sleep 1; done
xdotool search --name '^World of Warcraft$' >/dev/null || { echo "FAIL: the stand-in WoW never opened"; tail -30 build/umu-wow.log; exit 1; }
sleep 2

for name in 'Battle.net' 'World of Warcraft'; do
  id=$(xdotool search --name "^$name\$" | head -1)
  echo "$name window: $(xprop -id "$id" WM_CLASS _NET_WM_PID | tr '\n' ' ')"
done

python3 - <<'PY'
from offhand_companion import window
x = window.X11()
found = window.wow_windows()
print("the Companion finds:", [(hex(w), x.classes(w), x.title(w)) for w in found])
assert len(found) == 1, "expected exactly WoW's window"
assert x.title(found[0]) == "World of Warcraft", "found the wrong window"
assert window.find_wow() == found[0]
print("OK: WoW found under UMU/Proton, Battle.net left alone")
PY
