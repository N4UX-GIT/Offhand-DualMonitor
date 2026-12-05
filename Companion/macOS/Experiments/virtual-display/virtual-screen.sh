#!/bin/sh
# Create a named, independent source using the installed BetterDisplay CLI.
set -eu
mode=${1:-4500x1112}
case "$mode" in
    *[!0-9x]*|*x*x*|x*|*x|'') echo 'Usage: sh virtual-screen.sh WIDTHxHEIGHT' >&2; exit 2 ;;
    *x*) ;;
    *) echo 'Expected WIDTHxHEIGHT' >&2; exit 2 ;;
esac
width=${mode%x*}; height=${mode#*x}
if [ "${#width}" -gt 5 ] || [ "${#height}" -gt 5 ] ||
   [ "$width" -lt 960 ] || [ "$height" -lt 600 ] || [ "$width" -gt 16384 ] || [ "$height" -gt 16384 ]; then
    echo 'Select a source mode within the Companion canvas limits.' >&2; exit 2
fi
cli=${BETTERDISPLAY_CLI:-/Applications/BetterDisplay.app/Contents/MacOS/BetterDisplay}
[ -x "$cli" ] || { echo 'Open BetterDisplay on the Mac, or create an extended virtual screen manually.' >&2; exit 1; }
uuid=$(uuidgen)
case "$uuid" in ''|*[!a-fA-F0-9-]*) echo 'Could not obtain a session identifier.' >&2; exit 1 ;; esac
name="Offhand-Probe-$uuid"
definition() { "$cli" "$1" -type=VirtualScreen -objectType=virtualScreen "-name=$name" "$2"; }
echo "Probe screen: $name"
cleanup() {
    # The definition can exist even if create or connect stopped partway.
    if ! definition set -connected=off; then
        echo "Check BetterDisplay and disconnect $name if present." >&2; return 1
    fi
    checks=0
    until [ "$(definition get -connected)" = 'off' ]; do
        checks=$((checks + 1))
        if [ "$checks" -ge 4 ]; then
            echo "Could not verify disconnection. Check $name in BetterDisplay." >&2; return 1
        fi
        sleep 1
    done
    echo "Verified disconnected. Check the display arrangement. The test definition can be discarded in BetterDisplay: $name"
}
trap 'cleanup || exit 1' 0
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
"$cli" create -type=VirtualScreen "-virtualScreenName=$name" -useResolutionList=on \
    "-resolutionList=$mode" -virtualScreenHiDPI=off
definition set -connected=on
# A connected definition and an active mode are two separate observations.
attempt=0
while :; do
    current=$("$cli" get -type=VirtualScreen -objectType=display "-name=$name" -resolution) || current=''
    [ "$current" = "$mode" ] && break
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 8 ]; then
        echo "Could not verify $mode on $name. Last resolution: $current" >&2; exit 1
    fi
    sleep 1
done
echo "Source reports $mode. Keep this Terminal open while projecting."
echo 'After stopping projection and restoring WoW, press Return to disconnect the probe screen.'
IFS= read -r answer || :
