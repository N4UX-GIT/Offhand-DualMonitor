#!/bin/sh
# Inside Bazzite's own image (run as root in a container of ghcr.io/ublue-os/bazzite*). Checks, in order:
# what the image already has, that the .rpm installs with all its dependencies (as rpm-ostree layering would),
# the unit tests, the two-monitor X smoke test, the app's window code, and on the KDE image, KDE Plasma on
# Wayland with KWin itself.
set -eu
SRC=$(cd "$(dirname "$0")/.." && pwd)
cp -r "$SRC" /tmp/oc && cd /tmp/oc
. /etc/os-release
echo "=== $PRETTY_NAME (${IMAGE_NAME:-?} ${IMAGE_TAG:-})"
echo "=== Already in the image (no layering needed for these):"
for p in python3 python3-gobject gtk4 python3-xlib xrandr xwininfo xprop xdotool wmctrl glib2 kwin-wayland gnome-shell; do
  if rpm -q "$p" >/dev/null 2>&1; then echo "  yes  $p"; else echo "  no   $p"; fi
done
echo "=== Build the .rpm and install it with its dependencies (what rpm-ostree install resolves too)"
dnf -y -q install rpm-build >/dev/null
dnf -y -q install mingw64-gcc >/dev/null 2>&1 || echo "  (no MinGW here: the .rpm is built without the frame helper)"
packaging/build-rpm.sh
dnf -y -q install ./dist/offhand-companion-*.noarch.rpm
rpm -q offhand-companion
offhand-companion --version
echo "=== Unit tests"
python3 -m unittest discover -s tests
echo "=== Two-monitor X smoke test (Openbox, xfwm4)"
dnf -y -q install xorg-x11-server-Xorg xorg-x11-drv-dummy openbox xfwm4 xorg-x11-server-Xvfb xorg-x11-xauth >/dev/null
sh tests/x-smoke.sh openbox xfwm4
echo "=== The app's window code loads"
HOME=$(mktemp -d) xvfb-run -a python3 tests/gui-smoke.py /usr/lib/offhand-companion
echo "=== The per-user install (no root, no layering) as a normal user"
dnf -y -q remove offhand-companion >/dev/null
packaging/build-tarball.sh
useradd -m player
mkdir -p /tmp/ut && tar -C /tmp/ut -xzf dist/offhand-companion-*.tar.gz && chmod -R a+rX /tmp/ut
su player -c 'cd /tmp/ut/offhand-companion-*/ && sh install.sh && ~/.local/bin/offhand-companion --version \
  && ~/.local/bin/offhand-companion layout split && test -f ~/.local/share/applications/offhand-companion.desktop \
  && PATH="$HOME/.local/bin:$PATH" offhand-companion autostart on \
  && grep -q "^Exec=$(cd ~ && pwd -P)/.local/bin/offhand-companion watch" ~/.config/autostart/offhand-companion-watch.desktop \
  && sh install.sh uninstall && test ! -e ~/.local/bin/offhand-companion && echo "ok: per-user install"'
dnf -y -q install ./dist/offhand-companion-*.noarch.rpm >/dev/null
if command -v kwin_wayland >/dev/null 2>&1; then
  echo "=== KDE Plasma on Wayland: KWin, two virtual outputs, XWayland"
  dnf -y -q install dbus-daemon xorg-x11-server-Xwayland >/dev/null 2>&1 || true
  dbus-run-session -- sh tests/kwin-smoke.sh
fi
echo "=== Bazzite checks passed"
