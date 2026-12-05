#!/bin/sh
# Verify the end-user ZIP and launch the executable from the unpacked app.
set -eu

archive=${1:?expected package ZIP}
screens=${2:?expected output folder for screenshots}
revision=${3:?expected source revision}
unpacked=$(mktemp -d)
trap 'rm -rf "$unpacked"' EXIT
ditto -x -k "$archive" "$unpacked"

package="$unpacked/Offhand Companion for Mac"
app="$package/Offhand Companion.app"
plist="$app/Contents/Info.plist"
binary="$app/Contents/MacOS/OffhandCompanion"
test -s "$package/READ ME FIRST.txt"
test -x "$binary"
test -s "$app/Contents/Resources/offhand-logo.png"
plutil -lint "$plist"
test "$(plutil -extract OffhandSourceRevision raw -o - "$plist")" = "$revision"
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$plist")
test "$minimum" = "13.0"
for cpu in arm64 x86_64; do
	xcrun lipo "$binary" -verify_arch "$cpu"
	version=$(xcrun vtool -arch "$cpu" -show-build "$binary" | awk '$1 == "minos" {print $2}')
	case "$version" in
		"$minimum"|"$minimum.0") ;;
		*) echo "Expected macOS $minimum minimum for $cpu, found '$version'." >&2; exit 1 ;;
	esac
done
codesign --verify --strict --all-architectures --verbose=2 "$app"
"$binary" --render-screens "$screens"
test -s "$screens/6-multiple-workspaces.png"
echo "Verified both slices and launched the packaged app on $(uname -m), macOS $(sw_vers -productVersion)."
