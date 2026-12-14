# Linux support

## Native Linux Companion

[Linux tester downloads](https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases)
are maintained separately from the Windows portable ZIP. Linux by Abysmal Kabal.
Choose the package for your distribution or the per-user install. Run only one
window-placement tool at a time. See the [install guide](https://github.com/Abysmal-Kabal/offhand-linux-companion-releases#readme)
and [release review process](../Release/Linux/README.md).

## Windows Companion under Wine

Running the Windows Companion under Wine is an **experimental compatibility
path**, not native Linux support. The Companion now falls back from
`Process.MainModule` to `QueryFullProcessImageName` with limited process access
after any failure from the preferred .NET probe. This includes the
`ArgumentOutOfRangeException` Wine Mono can raise when another process exposes
an empty module collection. That API is provided by Wine and addresses the
known executable-path detection failure reported in issue #15. WoW and the
Companion must run as the same user and in the same
`WINEPREFIX`; separate prefixes use separate Wine servers and cannot discover
or control one another through the existing Win32 process/window APIs.

The Wine/Proton runner must also match the one currently hosting WoW. A Wine
client from another runner version may refuse the prefix's active wineserver
with a `wine client error: version mismatch` message. In Lutris, check both the
configured Wine prefix and runner version for the Battle.net entry, then use
that runner's `wine` binary for the Companion.

## Running alongside Lutris

Create a launcher such as the following, replacing every example path with the
paths configured on your system:

```bash
#!/usr/bin/env bash
set -euo pipefail

export WINEPREFIX="${HOME}/Games/battlenet"
WINE_BIN="${HOME}/.local/share/Steam/compatibilitytools.d/GE-Proton11-7-x86_64/files/bin/wine"
COMPANION_EXE="${HOME}/Documents/Offhand-Companion/Offhand.exe"

"${WINE_BIN}" "${COMPANION_EXE}" &
```

Make the launcher executable, then either run it before Battle.net or select it
as the Battle.net entry's **Pre-launch script** in Lutris. Leave **Wait for
pre-launch script completion** disabled so Lutris can continue launching
Battle.net while the Companion remains open. The example runner name and paths
are illustrative; copying them verbatim is not expected to work on another
machine.

If Wine reports a version mismatch, close every application using that prefix
and relaunch Battle.net and the Companion with the same Lutris runner. Do not
mix a system `wine` executable with a running GE-Proton wineserver.

The expected addon layout is:

```text
<WoW client>/Interface/AddOns/Offhand/Offhand_Forever.toc
<WoW client>/Interface/AddOns/Offhand/Core/
<WoW client>/Interface/AddOns/Offhand/Locales/
<WoW client>/Interface/AddOns/Offhand/Media/
<WoW client>/Interface/AddOns/Offhand/UI/
```

`.../AddOns/Offhand/Offhand/Offhand_Forever.toc` is an incorrectly nested
manual install. Move the inner `Offhand` directory up one level. The packaged
addon ZIP already has one `Offhand` root directory; the TOCs and their folder
references do not need to be renamed for Linux.

Download the named addon or complete-package asset from the release, rather
than GitHub's automatically generated source archive. Extract it with a ZIP
tool that preserves directories (for example `unzip` or `bsdtar`). Some older
prerelease ZIPs were produced with Windows-style backslash entry separators;
Linux extractors that treated those separators literally created flattened
filenames. Current packages use portable forward-slash entries and should not
require a custom "deflatten" script. Verify the resulting layout above before
starting WoW.

Wine validation should cover process discovery, addon verification, display
enumeration and identification, Span, Restore, topology generation, a complete WoW
exit, and Forever cold-launch recovery. XWayland/Wine and compositor behavior
can differ, so a successful addon check alone is not proof that window movement
and clipping work. If an automatic window operation fails, the Companion pauses
automatic retries for that WoW process so it does not repeatedly fight the
desktop compositor. Review the activity-log diagnostic and use **Span WoW Now**
for an explicit retry after correcting the runner, prefix, permissions, or
display selection.
