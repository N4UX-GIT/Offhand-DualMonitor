#!/bin/sh
# Offhand Companion for Linux: install for this user only (Offhand is designed and made by N4UX).
# No root, no package manager, nothing in system folders: for Bazzite and other read-only (atomic) systems,
# or anywhere you'd rather not install a package. Everything goes under your home folder.
#   sh install.sh            install (or update)
#   sh install.sh uninstall  remove it again
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APP="$DATA/offhand-companion"
BIN="$HOME/.local/bin"
LAUNCHER="$BIN/offhand-companion"
DESKTOP="$DATA/applications/offhand-companion.desktop"
ICON="$DATA/icons/hicolor/256x256/apps/offhand-companion.png"

if [ "${1:-install}" = "uninstall" ]; then
    if [ -x "$LAUNCHER" ]; then
        "$LAUNCHER" autostart off >/dev/null 2>&1 || true
        "$LAUNCHER" stop >/dev/null 2>&1 || true
    fi
    rm -rf "$APP" "$LAUNCHER" "$DESKTOP" "$ICON"
    echo "Removed. Your settings are kept in ~/.config/offhand-companion (delete that folder too to forget them)."
    exit 0
fi

# What the Companion needs from the system (Bazzite and Fedora desktops already have all of it)
missing=""
command -v python3 >/dev/null 2>&1 || missing="$missing python3"
python3 -c "import Xlib" 2>/dev/null || missing="$missing python3-xlib"
command -v xrandr >/dev/null 2>&1 || missing="$missing xrandr"
if [ -n "$missing" ]; then
    echo "Missing:$missing. Install those with your system's package manager first."
    exit 1
fi
python3 -c "import gi; gi.require_version('Gtk', '4.0')" 2>/dev/null \
    || echo "Note: GTK 4 for Python isn't installed, so the window won't open; every command still works."

mkdir -p "$APP/offhand_companion" "$APP/packaging" "$BIN" "$(dirname "$DESKTOP")" "$(dirname "$ICON")"
rm -f "$APP"/offhand_companion/*.py
cp "$HERE"/offhand_companion/*.py "$APP/offhand_companion/"
cp "$HERE/packaging/offhand-companion.png" "$APP/packaging/"
cp "$HERE/packaging/offhand-companion.png" "$ICON"
cp "$HERE/NOTICE" "$APP/" 2>/dev/null || true
rm -f "$APP/offhand-frame.exe"
[ -f "$HERE/offhand-frame.exe" ] && cp "$HERE/offhand-frame.exe" "$APP/"
mkdir -p "$APP/docs" && cp "$HERE/docs/GETTING_STARTED.md" "$APP/docs/" 2>/dev/null || true

# The launcher: runs the Companion from its folder with the system's Python
cat > "$LAUNCHER" <<LAUNCH
#!/bin/sh
# Offhand Companion for Linux (Offhand is designed and made by N4UX)
exec python3 -I -c 'import sys; sys.path.insert(0, sys.argv.pop(1)); from offhand_companion.cli import main; sys.exit(main(sys.argv[1:]))' "$APP" "\$@"
LAUNCH
chmod 755 "$LAUNCHER"

sed -e "s|^Exec=offhand-companion|Exec=\"$LAUNCHER\"|" "$HERE/packaging/offhand-companion.desktop" > "$DESKTOP"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$(dirname "$DESKTOP")" 2>/dev/null || true

echo "Installed $("$LAUNCHER" --version) for $(id -un) in $APP"
echo "Open it from the app menu (Offhand Companion), or run: $LAUNCHER"
case ":$PATH:" in
    *":$BIN:"*) ;;
    *) echo "Tip: $BIN isn't on your PATH in this terminal; open a new terminal, or use the full path above." ;;
esac
