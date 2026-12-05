#!/bin/sh
# User-level Google Chrome native messaging host for this experiment.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
name=org.offhand.workspace_probe
origin=chrome-extension://agigllenddccmjaenhbbblhhmhaiabid/
install_dir="$HOME/Library/Application Support/Offhand Workspace Probe"
manifest_dir="$HOME/Library/Application Support/Google/Chrome/NativeMessagingHosts"
manifest="$manifest_dir/$name.json"
host="$install_dir/input-host"
if [ -f "$manifest" ]; then
    registered=$(/usr/bin/plutil -extract path raw "$manifest")
    [ "$registered" = "$host" ] || { echo "Another host is registered at $manifest." >&2; exit 1; }
fi
case "${1:-install}" in
    uninstall)
        rm -f "$manifest" "$host"
        rmdir "$install_dir" 2>/dev/null || :
        echo 'Removed the probe host and its Chrome registration.'
        exit 0 ;;
    install) ;;
    *) echo 'Usage: sh install-input-host.sh [install|uninstall]' >&2; exit 2 ;;
esac
umask 077
mkdir -p "$install_dir" "$manifest_dir"
stage=$(mktemp -d "$install_dir/build.XXXXXX")
trap 'rm -f "$stage/input-host" "$stage/manifest"; rmdir "$stage"' 0
processes="$here/native/MacWoWProcesses.swift"
[ -f "$processes" ] || processes="$here/../../App/Sources/OffhandCore/MacWoWProcesses.swift"
export MACOSX_DEPLOYMENT_TARGET=13.0
/usr/bin/xcrun swiftc -O "$processes" "$here/native/Gesture.swift" "$here/native/Target.swift" \
    "$here/native/Session.swift" "$here/native/main.swift" -o "$stage/input-host"
/usr/bin/codesign --force --sign - --identifier "$name" "$stage/input-host"
/usr/bin/plutil -create xml1 "$stage/manifest"
/usr/bin/plutil -insert name -string "$name" "$stage/manifest"
/usr/bin/plutil -insert description -string 'Offhand projected Workspace mouse input' "$stage/manifest"
/usr/bin/plutil -insert path -string "$host" "$stage/manifest"
/usr/bin/plutil -insert type -string stdio "$stage/manifest"
/usr/bin/plutil -insert allowed_origins -json '[]' "$stage/manifest"
/usr/bin/plutil -insert allowed_origins.0 -string "$origin" "$stage/manifest"
/usr/bin/plutil -convert json "$stage/manifest"
mv -f "$stage/input-host" "$host"
mv -f "$stage/manifest" "$manifest"
echo "Installed $host"
echo 'Load the extracted projector folder as an unpacked Chrome extension and click its toolbar icon.'
