#!/bin/sh
# KDE Plasma on Wayland (Bazzite's default desktop): KWin with a virtual two-output screen and XWayland, a
# stand-in WoW (an X11 window, as Wine makes it), and the Companion spanning it with each way it has: the KWin
# script, full screen over chosen monitors, and the borderless window.
# Run: dbus-run-session -- sh tests/kwin-smoke.sh   (needs kwin_wayland with the virtual backend, and Xwayland)
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
export HOME="$WORK/home" XDG_CONFIG_HOME="$WORK/home/.config" XDG_STATE_HOME="$WORK/home/.state"
export XDG_RUNTIME_DIR="$WORK/run"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"
GAME="$HOME/.wine/drive_c/Program Files (x86)/World of Warcraft/_forever_"
mkdir -p "$GAME/Interface/AddOns/Offhand/Core"
printf '## Version: 2.1.5\r\n## X-Offhand-Companion-Protocol: 1\r\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\r\n## X-Offhand-Topology-Schemas: 1,2,3\r\n## X-Offhand-Max-Workspaces: 3\r\n' > "$GAME/Interface/AddOns/Offhand/Offhand_Forever.toc"
export FILE="$GAME/Interface/AddOns/Offhand/Core/CompanionTopology.lua" HERE
cat > "$WORK/inner.sh" <<'INNER'
#!/bin/sh
set -eu
exec >"$HOME/dual.log" 2>&1
export XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE
cd "$HERE"
for i in 1 2 3 4 5 6 7 8 9 10; do xrandr --listmonitors >/dev/null 2>&1 && break; sleep 1; done
echo "--- KWin $(kwin_wayland --version 2>/dev/null | tail -1), DISPLAY=$DISPLAY WAYLAND_DISPLAY=$WAYLAND_DISPLAY"
xrandr --listmonitors
python3 tests/fake_wow_window.py wowforever.exe 2>"$HOME/fake.log" &
FAKE=$!
sleep 3
P="python3 -m offhand_companion"
$P status
L=$(xrandr --listmonitors | awk 'NR==2 {print $NF}'); R=$(xrandr --listmonitors | awk 'NR==3 {print $NF}')
$P layout dual >/dev/null
$P choose --mainhand "$R" --workspace "$L"
fails=0
for m in kwin fullscreen borderless auto; do
  $P method $m >/dev/null
  if $P span; then
    grep -E "physical|game =|workspace =" "$FILE"
    echo "ok: kde-wayland $m"
  else
    echo "FAILED: kde-wayland $m"; fails=$((fails + 1))
  fi
  $P restore >/dev/null || true
  sleep 1
done
kill $FAKE 2>/dev/null || true
# The way Automatic picks on KDE Wayland must work; the others are reported
$P method auto >/dev/null
echo "failed ways: $fails"
INNER
chmod +x "$WORK/inner.sh"
timeout -k 5 90 kwin_wayland --virtual --xwayland --output-count 2 --width 1920 --height 1080 --no-lockscreen \
  --exit-with-session "$WORK/inner.sh" >"$WORK/kwin.log" 2>&1 || true
# KWin versions differ in whether they forward the session's stdout.
cat "$HOME/dual.log" || true
grep -q "^ok: kde-wayland auto" "$HOME/dual.log" || { echo "--- kwin log:"; tail -30 "$WORK/kwin.log"; rm -rf "$WORK"; exit 1; }

# One wide output: the split and the custom layouts (a window over part of the display, placed by KWin)
cat > "$WORK/wide.sh" <<'INNER'
#!/bin/sh
set -eu
exec >"$HOME/wide.log" 2>&1
export XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE
cd "$HERE"
for i in 1 2 3 4 5 6 7 8 9 10; do xrandr --listmonitors >/dev/null 2>&1 && break; sleep 1; done
xrandr --listmonitors
python3 tests/fake_wow_window.py wowforever.exe 2>/dev/null &
FAKE=$!
sleep 3
P="python3 -m offhand_companion"
$P method auto >/dev/null
$P choose --mainhand "$(xrandr --listmonitors | awk 'NR==2 {print $NF}')" >/dev/null
$P layout split >/dev/null
$P side right >/dev/null
$P span && grep -q 'game = { x = 1920, y = 0, width = 1920, height = 1080 }' "$FILE" && echo "ok: kde-wayland split"
$P restore >/dev/null; sleep 1
$P custom --width 2880 --workspace 960 --edge right >/dev/null
$P span && grep -q 'physicalWidth = 2880, physicalHeight = 1080' "$FILE" \
  && grep -q 'game = { x = 960, y = 0, width = 1920, height = 1080 }' "$FILE" && echo "ok: kde-wayland custom"
$P restore >/dev/null; sleep 1
python3 -c "import sys; sys.path.insert(0, '.'); from offhand_companion import core
s = core.Settings.load(); s.wine_frame = [4, 30, 4, 4]; s.save()"
$P span && grep -q 'physicalWidth = 2880, physicalHeight = 1080' "$FILE" \
  && grep -q 'game = { x = 960, y = 0, width = 1920, height = 1080 }' "$FILE" && echo "ok: kde-wayland frame hidden"
$P restore >/dev/null
kill $FAKE 2>/dev/null || true
INNER
chmod +x "$WORK/wide.sh"
timeout -k 5 90 kwin_wayland --virtual --xwayland --output-count 1 --width 3840 --height 1080 --no-lockscreen \
  --exit-with-session "$WORK/wide.sh" >"$WORK/kwin2.log" 2>&1 || true
cat "$HOME/wide.log" || true
for want in split custom "frame hidden"; do
  grep -q "^ok: kde-wayland $want" "$HOME/wide.log" || { echo "FAILED: kde-wayland $want"; tail -30 "$WORK/kwin2.log"; rm -rf "$WORK"; exit 1; }
done
rm -rf "$WORK"
