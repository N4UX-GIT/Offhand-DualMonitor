#!/bin/sh
# Builds "Offhand Helper.app" on this Mac from offhand-mac.js, using only tools macOS ships with
# (osacompile, PlistBuddy, sips, codesign). Built here rather than downloaded, the app opens without
# Gatekeeper's warning, and no paid certificate is needed.
#
#   sh build-mac-app.sh                       builds ~/Applications/Offhand Helper.app
#   sh build-mac-app.sh "/path/to/Some.app"   builds it there instead
#
# Offhand and Offhand Companion are designed and made by N4UX (github.com/N4UX-GIT/Offhand-DualMonitor).
# Run this with `sh` from Terminal: a downloaded script double-clicked
# in Finder would itself be blocked.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
script="$here/offhand-mac.js"
app=${1:-"$HOME/Applications/Offhand Helper.app"}
version="0.1.0"

if [ "$(uname -s)" != "Darwin" ]; then
	echo "This builds a macOS app: run it on a Mac." >&2
	exit 1
fi
if [ ! -f "$script" ]; then
	echo "offhand-mac.js isn't next to this script ($here)." >&2
	exit 1
fi

echo "Building $app ..."
mkdir -p "$(dirname "$app")"
rm -rf "$app"
osacompile -l JavaScript -o "$app" "$script"

plist="$app/Contents/Info.plist"
set_key() {
	/usr/libexec/PlistBuddy -c "Set :$1 \"$2\"" "$plist" 2>/dev/null \
		|| /usr/libexec/PlistBuddy -c "Add :$1 string \"$2\"" "$plist"
}
# who made it, as Finder's Get Info, the About box and macOS's permission prompts show it
set_key CFBundleName "Offhand Helper"
set_key CFBundleDisplayName "Offhand Helper"
set_key CFBundleIdentifier "io.github.n4ux-git.offhand.helper.macos"
set_key CFBundleShortVersionString "$version"
set_key CFBundleVersion "$version"
set_key CFBundleGetInfoString "Offhand Helper $version for macOS, by N4UX"
set_key NSHumanReadableCopyright "© 2026 N4UX (Offhand Project). All rights reserved."
set_key NSAppleEventsUsageDescription "Offhand Helper (by N4UX) moves the World of Warcraft window across your displays."

# Offhand's logo as the app's icon, where it's at hand (the tester kit carries it; the repo has it in Media)
for logo in "$here/offhand-logo.png" "$here/../../Media/offhand-logo.png"; do
	if [ -f "$logo" ]; then
		# (resized to an icon's standard 512 px first: the logo is 1023 px, which icns won't take)
		tmp=$(mktemp -d)
		if sips -z 512 512 "$logo" --out "$tmp/icon.png" >/dev/null 2>&1 \
			&& sips -s format icns "$tmp/icon.png" --out "$app/Contents/Resources/applet.icns" >/dev/null 2>&1; then
			echo "Icon: Offhand's logo."
		fi
		rm -rf "$tmp"
		break
	fi
done

# A local (ad-hoc) signature: what Apple silicon needs to run it; it names no developer
codesign --force --deep --sign - "$app"
# (built here, it carries no download mark; cleared anyway in case the folder came from a download)
xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
touch "$app"

echo "Done: $app"
echo "Open it from Finder. The first time it moves WoW, macOS asks to let Offhand Helper control your"
echo "computer: allow it in System Settings > Privacy & Security > Accessibility."
