#!/bin/sh
# Builds "Offhand Companion.app" (the native macOS app in App/) on this Mac, with Apple's free command-line
# tools: no Xcode project, no Apple Developer account. Built here, it opens without Gatekeeper's warning.
#
#   sh build-app.sh                       builds ~/Applications/Offhand Companion.app
#   sh build-app.sh "/path/to/Some.app"   builds it there instead
#   sh build-app.sh --universal "/path/to/Some.app"   includes both Apple silicon and Intel
#
# Offhand and Offhand Companion are designed and made by N4UX (github.com/N4UX-GIT/Offhand-DualMonitor).
# This is the macOS edition of his Companion.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
pkg="$here/App"
universal=false
if [ "${1:-}" = "--universal" ]; then
	universal=true
	shift
fi
app=${1:-"$HOME/Applications/Offhand Companion.app"}
version="0.1.0"
revision=$(git -C "$here" rev-parse --short=8 HEAD 2>/dev/null || echo local)
bundle_id="io.github.n4ux-git.offhand.companion.macos"

if [ "$(uname -s)" != "Darwin" ]; then
	echo "This builds a macOS app: run it on a Mac." >&2
	exit 1
fi
if ! xcrun --find swift >/dev/null 2>&1; then
	echo "Apple's command-line tools aren't installed. Run:  xcode-select --install" >&2
	echo "then run this again." >&2
	exit 1
fi
echo "Swift: $(swift --version 2>&1 | head -n 1)"

cd "$pkg"
echo "Checking the layout rules against the tested reference files..."
swift run OffhandCoreChecks

echo "Building the app (release)..."
build_binary() {
	swift build -c release --product OffhandCompanion "$@" >&2 || return 1
	path=$(swift build -c release --show-bin-path "$@") || return 1
	printf '%s\n' "$path/OffhandCompanion"
}
if [ "$universal" = true ]; then
	arm_binary=$(build_binary --arch arm64)
	intel_binary=$(build_binary --arch x86_64)
else
	bin=$(build_binary)
fi

echo "Assembling $app ..."
mkdir -p "$(dirname "$app")"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
if [ "$universal" = true ]; then
	xcrun lipo -create "$arm_binary" "$intel_binary" -output "$app/Contents/MacOS/OffhandCompanion"
else
	cp "$bin" "$app/Contents/MacOS/OffhandCompanion"
fi

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>OffhandCompanion</string>
	<key>CFBundleIdentifier</key><string>$bundle_id</string>
	<key>CFBundleName</key><string>Offhand Companion</string>
	<key>CFBundleDisplayName</key><string>Offhand Companion</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$version</string>
	<key>CFBundleVersion</key><string>$version</string>
	<key>OffhandSourceRevision</key><string>$revision</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleGetInfoString</key><string>Offhand Companion $version for macOS, by N4UX</string>
	<key>NSHumanReadableCopyright</key><string>© 2026 N4UX (Offhand Project). All rights reserved.</string>
	<key>LSMinimumSystemVersion</key><string>13.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# Offhand's logo as the icon (resized to a standard 512 px first: the logo is 1023 px)
for logo in "$here/../../Media/offhand-logo.png" "$here/offhand-logo.png"; do
	if [ -f "$logo" ]; then
		tmp=$(mktemp -d)
		if sips -z 512 512 "$logo" --out "$tmp/icon.png" >/dev/null 2>&1 \
			&& sips -s format icns "$tmp/icon.png" --out "$app/Contents/Resources/AppIcon.icns" >/dev/null 2>&1; then
			echo "Icon: Offhand's logo."
		fi
		# and in the dashboard's header, as on Windows
		sips -z 256 256 "$logo" --out "$app/Contents/Resources/offhand-logo.png" >/dev/null 2>&1 || true
		rm -rf "$tmp"
		break
	fi
done

# a free local (ad-hoc) signature: what Apple silicon needs to run it; it names no developer
codesign --force --sign - "$app"
touch "$app"

echo
echo "Done: $app"
echo "Open it from Finder (or: open \"$app\")."
echo "Moving WoW's window needs Accessibility: allow Offhand Companion when macOS asks. After a rebuild,"
echo "macOS may ask again (or list it twice: remove the old entry, add the new app)."
