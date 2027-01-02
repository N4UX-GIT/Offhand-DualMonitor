#!/bin/sh
# Spans a stand-in WoW window on a real X server with two RandR monitors (LEFT 1280x1440, RIGHT 2560x1440),
# under each window manager given, with each placement way, and checks the layout file and an exact Restore.
# Needs root (it starts Xorg with the dummy driver). Usage: tests/x-smoke.sh openbox xfwm4
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
export DISPLAY=:7 XDG_SESSION_TYPE=x11 HOME="$WORK/home" XDG_CONFIG_HOME="$WORK/home/.config" XDG_STATE_HOME="$WORK/home/.state"
cleanup() { kill $EXTRA $FAKE $WMPID 2>/dev/null || true; kill $XPID 2>/dev/null || true; rm -rf "$WORK"; }
EXTRA= FAKE= WMPID= XPID=
trap cleanup EXIT
Xorg :7 -config "$HERE/tests/dummy-xorg.conf" -noreset -nolisten tcp -logfile "$WORK/xorg.log" >/dev/null 2>&1 &
XPID=$!
for i in 1 2 3 4 5 6 7 8 9 10; do xrandr --listmonitors >/dev/null 2>&1 && break; sleep 1; done
OUT=$(xrandr --query | awk '/ connected/ {print $1; exit}')
two() { xrandr --delmonitor WIDE >/dev/null 2>&1 || true
        xrandr --setmonitor RIGHT 2560/600x1440/300+1280+0 none >/dev/null
        xrandr --setmonitor LEFT 1280/300x1440/300+0+0 "$OUT" >/dev/null; }
one() { xrandr --delmonitor RIGHT >/dev/null; xrandr --delmonitor LEFT >/dev/null
        xrandr --setmonitor WIDE 3840/900x1440/300+0+0 "$OUT" >/dev/null; }
two
xrandr --listmonitors
GAME="$HOME/.wine/drive_c/Program Files (x86)/World of Warcraft/_forever_"
mkdir -p "$GAME/Interface/AddOns/Offhand/Core"
printf '## Version: 2.1.5\r\n## X-Offhand-Companion-Protocol: 1\r\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\r\n## X-Offhand-Topology-Schemas: 1,2,3\r\n## X-Offhand-Max-Workspaces: 3\r\n' > "$GAME/Interface/AddOns/Offhand/Offhand_Forever.toc"
FILE="$GAME/Interface/AddOns/Offhand/Core/CompanionTopology.lua"
printf '%s\r\n' '-- existing layout from the player' 'OffhandCompanionTopology = nil' > "$FILE"
cp "$FILE" "$WORK/original.lua"
cd "$HERE"
P="python3 -m offhand_companion"
report() {
  echo "--- what the X server shows:"; cat "$WORK/fake.log"; ps -e -o pid,comm | grep -E "openbox|xfwm4|python" || true
  xprop -root _NET_SUPPORTING_WM_CHECK _NET_CLIENT_LIST || true
  xdotool search --classname wowforever.exe || true
  python3 -c "import sys; sys.path.insert(0, '.'); from offhand_companion import window
x = window.X11(); ids = x.words(x.root, '_NET_CLIENT_LIST', x.Xatom.WINDOW)
print('clients', ids, [(i, x.classes(i), x.viewable(i)) for i in ids])" || true
  tail -5 "$WORK/xorg.log"
}
where() { python3 -c "import sys; sys.path.insert(0, '.'); from offhand_companion import window; print(window.geometry(window.find_wow()))"; }
for wm in "$@"; do
  [ -n "$WMPID" ] && kill $WMPID 2>/dev/null && sleep 1
  [ -n "$FAKE" ] && kill $FAKE 2>/dev/null
  $wm --replace >/dev/null 2>&1 &
  WMPID=$!
  sleep 3
  # As in real use, the game opens once the desktop (its window manager) is up
  python3 tests/fake_wow_window.py wowforever.exe 2>"$WORK/fake.log" &
  FAKE=$!
  sleep 2
  $P choose --mainhand RIGHT --workspace LEFT >/dev/null
  start=$(where)
  python3 tests/fake_wow_window.py wowforever.exe 2>"$WORK/extra.log" &
  EXTRA=$!
  sleep 2
  if $P span >"$WORK/ambiguous.log"; then echo "Spanned with two clients open"; exit 1; fi
  grep -q 'Several WoW windows' "$WORK/ambiguous.log"
  cmp "$FILE" "$WORK/original.lua"
  kill "$EXTRA"; wait "$EXTRA" || true
  EXTRA=
  [ "$(where)" = "$start" ]
  # Preview against a managed X11 stand-in. The bridge must remain byte-for-byte intact until Keep.
  python3 - "$FILE" <<'PY'
from pathlib import Path
import sys
from offhand_companion import core, window
s = core.Settings.load()
file = Path(sys.argv[1])
original = file.read_bytes()
wid = window.find_wow(strict=True)
before, style = window.geometry(wid), window.trial_style(wid)
def undo(seconds, geometry):
    assert file.read_bytes() == original and window.geometry(wid) != before
    return False
assert not core.span(s, trial_poll=undo)
assert file.read_bytes() == original and window.geometry(wid) == before
assert window.trial_style(wid) == style
assert core.span(s, trial_poll=lambda *_: True)
assert b'DUAL_DISPLAY' in file.read_bytes()
# Video settings can replace a Wine X window without restarting its process.
import time
from Xlib import display, protocol
from offhand_companion import session_state
bridge = file.read_bytes()
x = display.Display()
try:
    old = x.create_resource_object("window", wid)
    old.send_event(protocol.event.ClientMessage(window=wid, client_type=x.intern_atom("_OFFHAND_TEST_RECREATE_WINDOW"),
                                               data=(32, [0]*5)))
    x.sync()
finally:
    x.close()
for _ in range(100):
    new = window.find_wow()
    if new and new != wid:
        break
    time.sleep(0.05)
assert new and new != wid
messages = []
assert not core.span(s, messages.append, automatic=True)
assert ("Select PID %d" % window.client_identity(new)["pid"]) in " ".join(messages)
assert file.read_bytes() == bridge
session_state.select(s, new, s.wow_folder)
assert core.span(s)
assert core.restore(s) and file.read_bytes() == original
s.selected_client = {}
s.save()
PY
  start=$(where)
  for m in auto borderless; do
    $P method $m >/dev/null
    $P span || { report; exit 1; }
    grep -q 'game = { x = 1280, y = 0, width = 2560, height = 1440 }' "$FILE"
    grep -q 'workspace = { x = 0, y = 0, width = 1280, height = 1440 }' "$FILE"
    $P restore
    cmp "$FILE" "$WORK/original.lua"
    [ "$(where)" = "$start" ] || { echo "not back: $(where), was $start"; exit 1; }
    echo "ok: $wm $m"
  done
  $P aim on
  for width in 5120 6400; do
    $P span || { report; exit 1; }
    grep -q "physicalWidth = $width, physicalHeight = 1440" "$FILE"
    grep -q 'controllerAimActive = true' "$FILE"
    python3 -c 'from offhand_companion import window, clipping; rows = clipping.snapshot(window.find_wow()); assert sum(w*h for x,y,w,h in rows) == 3840*1440, rows'
    $P restore
    cmp "$FILE" "$WORK/original.lua"
    [ "$(where)" = "$start" ]
    $P swap
  done
  $P aim off
  echo "ok: $wm aligned and restored both orientations"
  echo '{"game":["RIGHT",0,0,2560,1440],"primary":"map","workspaces":{"map":["LEFT",640,500,640,700]}}' > "$WORK/plan.json"
  $P profile save Desk "$WORK/plan.json"
  $P method borderless >/dev/null
  $P span
  grep -q 'schema = 2' "$FILE"
  python3 -c 'from offhand_companion import window, clipping; rows = clipping.snapshot(window.find_wow()); assert sum(w*h for x,y,w,h in rows) == 2560*1440+640*700, rows'
  python3 -c 'import sys; from pathlib import Path; from offhand_companion.topology import INERT; Path(sys.argv[1]).write_bytes(INERT.encode())' "$FILE"
  $P repair
  grep -q 'primaryWorkspace = "map"' "$FILE"
  $P restore
  cmp "$FILE" "$WORK/original.lua"
  [ "$(where)" = "$start" ]
  $P layout auto >/dev/null
  # One super-ultrawide, halved (SPLIT_ULTRAWIDE): the layout's automatic choice with one display
  one; sleep 1; start=$(where)
  if $P span >"$WORK/disconnected.log"; then echo "Spanned on an unselected output"; exit 1; fi
  grep -q 'Saved display .* is disconnected' "$WORK/disconnected.log"
  if $P write; then echo "Wrote layout with a missing display"; exit 1; fi
  cmp "$FILE" "$WORK/original.lua"
  [ "$(where)" = "$start" ]
  $P choose --mainhand WIDE >/dev/null
  $P layout split >/dev/null; $P side right >/dev/null
  for m in auto borderless; do
    $P method $m >/dev/null
    $P span || { report; exit 1; }
    grep -q 'mode = "SPLIT_ULTRAWIDE"' "$FILE"
    grep -q 'game = { x = 1920, y = 0, width = 1920, height = 1440 }' "$FILE"
    grep -q 'workspace = { x = 0, y = 0, width = 1920, height = 1440 }' "$FILE"
    $P restore
    [ "$(where)" = "$start" ] || { echo "not back: $(where), was $start"; exit 1; }
    echo "ok: $wm split $m"
  done
  # Custom: WoW's window over part of the wide display (as the Windows Companion's partial span)
  $P custom --width 2400 --workspace 640 --edge right >/dev/null
  $P method auto >/dev/null
  $P span || { report; exit 1; }
  grep -q 'physicalWidth = 2400, physicalHeight = 1440' "$FILE"
  grep -q 'game = { x = 640, y = 0, width = 1760, height = 1440 }' "$FILE"
  grep -q 'workspace = { x = 0, y = 0, width = 640, height = 1440 }' "$FILE"
  [ "$(where)" = "1440,0 2400x1440" ] || { echo "custom window at $(where)"; exit 1; }
  $P restore
  [ "$(where)" = "$start" ] || { echo "not back: $(where), was $start"; exit 1; }
  echo "ok: $wm custom"
  # Wine's title bar hidden off screen: WoW's window 4/30/4/4 bigger than the layout, the layout itself exact
  python3 -c "import sys; sys.path.insert(0, '.'); from offhand_companion import core
s = core.Settings.load(); s.wine_frame = [4, 30, 4, 4]; s.hide_wine_frame = True; s.save()"
  $P span || { report; exit 1; }
  [ "$(where)" = "1436,-30 2408x1474" ] || { echo "hidden frame: window at $(where)"; exit 1; }
  grep -q 'physicalWidth = 2400, physicalHeight = 1440' "$FILE"
  grep -q 'game = { x = 640, y = 0, width = 1760, height = 1440 }' "$FILE"
  $P restore >/dev/null
  [ "$(where)" = "$start" ] || { echo "not back: $(where), was $start"; exit 1; }
  $P frame none >/dev/null
  echo "ok: $wm custom, Wine's frame hidden"
  $P layout auto >/dev/null
  two; sleep 1
  kill $FAKE; wait $FAKE 2>/dev/null || true; FAKE=
  $P choose --mainhand RIGHT --workspace LEFT >/dev/null
  python3 tests/watch-reopen.py || { report; exit 1; }
done
