#!/bin/sh
# The frame helper under real Wine: a stand-in Wow.exe with a Windows title bar on an X server (Openbox);
# the helper must take the title bar off, keep the drawing area's size and place, and leave the Linux window
# exactly the drawing area. Needs wine (64-bit), Xvfb, openbox, xwininfo, xdotool and the MinGW-w64 compiler.
set -eu
cd "$(dirname "$0")/../.."
packaging/build-helper.sh >/dev/null
test -f build/offhand-frame.exe
x86_64-w64-mingw32-gcc -O2 -municode -mwindows -o build/Wow.exe tests/wine/fake-wow.c

WORK=$(mktemp -d)
export WINEPREFIX="$WORK/prefix" WINEDEBUG=-all DISPLAY=:97
cleanup() { wineserver -k 2>/dev/null || /usr/lib/wine/wineserver -k 2>/dev/null || true; kill "$XV" "$WM" 2>/dev/null || true; rm -rf "$WORK"; }
Xvfb :97 -screen 0 1920x1080x24 >/dev/null 2>&1 & XV=$!
sleep 2
openbox >/dev/null 2>&1 & WM=$!
trap cleanup EXIT
wine wineboot -i >/dev/null 2>&1 || true
for _ in $(seq 30); do [ -f "$WINEPREFIX/user.reg" ] && break; sleep 1; done
cp build/Wow.exe build/offhand-frame.exe "$WINEPREFIX/drive_c/"
STATE="$WINEPREFIX/drive_c/fake-wow.txt"

wine 'C:\Wow.exe' 'C:\fake-wow.txt' >/dev/null 2>&1 &
for _ in $(seq 60); do [ -s "$STATE" ] && break; sleep 1; done
sleep 2
read -r cap0 x0 y0 w0 h0 < "$STATE"
echo "before: title bar=$cap0 drawing area ${w0}x${h0} at $x0,$y0"
[ "$cap0" = 1 ] || { echo "FAIL: the stand-in should start with a title bar"; exit 1; }

wine 'C:\offhand-frame.exe' --once >/dev/null 2>&1 || { echo "FAIL: the helper didn't find the WoW window"; exit 1; }
sleep 3
read -r cap1 x1 y1 w1 h1 < "$STATE"
echo "after:  title bar=$cap1 drawing area ${w1}x${h1} at $x1,$y1"
[ "$cap1" = 0 ] || { echo "FAIL: the title bar is still there"; exit 1; }
[ "$w1" = "$w0" ] && [ "$h1" = "$h0" ] || { echo "FAIL: the drawing area changed size"; exit 1; }
[ "$x1,$y1" = "$x0,$y0" ] || { echo "FAIL: the drawing area moved"; exit 1; }

# The Linux window is now just the drawing area (no frame drawn inside it)
XID=$(xdotool search --name "World of Warcraft" | head -1)
geo=$(xwininfo -id "$XID" | awk '/Width:/{w=$2} /Height:/{h=$2} END{print w "x" h}')
echo "Linux window: $geo"
[ "$geo" = "${w0}x${h0}" ] || { echo "FAIL: the Linux window isn't the drawing area"; exit 1; }

# Running normally: a second copy leaves at once (one per Wine install), and the helper quits when WoW is gone
wine 'C:\offhand-frame.exe' >/dev/null 2>&1 & H=$!
sleep 3
timeout 20 wine 'C:\offhand-frame.exe' >/dev/null 2>&1 || { echo "FAIL: a second copy didn't leave"; exit 1; }
kill -0 "$H" || { echo "FAIL: the helper quit while WoW was running"; exit 1; }
kill "$H" 2>/dev/null || true
wineserver -k 2>/dev/null || /usr/lib/wine/wineserver -k 2>/dev/null || true
sleep 2

# As Lutris runs it: the helper starts the game (a path with spaces, as Battle.net's), then frees its window
GAME="$WINEPREFIX/drive_c/Program Files (x86)/Fake Game"
mkdir -p "$GAME" && cp build/Wow.exe "$GAME/"
STATE2="$WINEPREFIX/drive_c/fake-wow2.txt"
wine 'C:\offhand-frame.exe' --launch 'C:\Program Files (x86)\Fake Game\Wow.exe' 'C:\fake-wow2.txt' >/dev/null 2>&1 &
for _ in $(seq 60); do
    if [ -s "$STATE2" ]; then read -r cap2 _rest < "$STATE2"; [ "$cap2" = 0 ] && break; fi
    sleep 1
done
[ -s "$STATE2" ] || { echo "FAIL: --launch didn't start the game"; exit 1; }
read -r cap2 x2 y2 w2 h2 < "$STATE2"
echo "launched: title bar=$cap2 drawing area ${w2}x${h2}"
[ "$cap2" = 0 ] && [ "$w2" = 1280 ] && [ "$h2" = 720 ] || { echo "FAIL: the launched game kept its title bar"; exit 1; }
# The Companion asks for a place and size (place.txt next to the helper): the helper sizes WoW from inside Wine
printf '0 0 1600 900\n' > "$WINEPREFIX/drive_c/place.txt"
for _ in $(seq 20); do
    read -r cap3 x3 y3 w3 h3 < "$STATE2"
    [ "$w3" = 1600 ] && [ "$h3" = 900 ] && break
    sleep 1
done
read -r cap3 x3 y3 w3 h3 < "$STATE2"
echo "placed: drawing area ${w3}x${h3} at $x3,$y3"
[ "$w3" = 1600 ] && [ "$h3" = 900 ] && [ "$x3" = 0 ] && [ "$y3" = 0 ] || { echo "FAIL: place.txt wasn't followed"; exit 1; }
XID=$(xdotool search --name "World of Warcraft" | tail -1)
geo=$(xwininfo -id "$XID" | awk '/Width:/{w=$2} /Height:/{h=$2} END{print w "x" h}')
echo "Linux window: $geo"
[ "$geo" = "1600x900" ] || { echo "FAIL: the Linux window didn't follow"; exit 1; }
echo "ok: frame helper"
