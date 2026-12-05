#!/bin/sh
# Exercise the provider command contract without configuring this machine's displays.
set -eu
root=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -f "$tmp/cli" "$tmp/uuidgen" "$tmp/sleep" "$tmp/log"; rmdir "$tmp"' 0
export PATH="$tmp:$PATH" BETTERDISPLAY_CLI="$tmp/cli" PROBE_LOG="$tmp/log"
cat > "$tmp/uuidgen" <<'EOF'
#!/bin/sh
echo 11111111-1111-4111-8111-111111111111
EOF
cat > "$tmp/sleep" <<'EOF'
#!/bin/sh
exit 0
EOF
cat > "$tmp/cli" <<'EOF'
#!/bin/sh
echo "$*" >> "$PROBE_LOG"
case "$*" in
  create*) [ "$scenario" != create-failed ] ;;
  'set '*'-connected=on') [ "$scenario" != connect-failed ] ;;
  'get '*'-resolution') if [ "$scenario" = wrong-mode ]; then echo 1920x1080; else echo 4500x1112; fi ;;
  'set '*'-connected=off') exit 0 ;;
  'get '*'-connected') if [ "$scenario" = still-connected ]; then echo on; else echo off; fi ;;
  *) exit 2 ;;
esac
EOF
chmod +x "$tmp/cli" "$tmp/uuidgen" "$tmp/sleep"
name=Offhand-Probe-11111111-1111-4111-8111-111111111111
for scenario in success create-failed connect-failed wrong-mode still-connected; do
    export scenario
    : > "$PROBE_LOG"
    rc=0
    sh "$root/virtual-screen.sh" 4500x1112 </dev/null >/dev/null 2>&1 || rc=$?
    if [ "$scenario" = success ]; then [ "$rc" = 0 ]; else [ "$rc" != 0 ]; fi
    [ "$(grep -c '^create ' "$PROBE_LOG")" = 1 ]
    [ "$(grep -Fxc "set -type=VirtualScreen -objectType=virtualScreen -name=$name -connected=off" "$PROBE_LOG")" = 1 ]
    if grep -v -F -- "$name" "$PROBE_LOG" | grep -q .; then exit 1; fi
    echo "PASS: $scenario"
done
: > "$PROBE_LOG"
if sh "$root/virtual-screen.sh" '1920x0' </dev/null >/dev/null 2>&1; then exit 1; fi
[ ! -s "$PROBE_LOG" ]
echo 'PASS: invalid dimensions reached no provider operation'
