# Offhand Security and Companion Verification

The approved layout roadmap follows the
[Companion interaction and release boundaries](docs/COMPANION-INTERACTION-AND-RELEASE-BOUNDARIES.md).
That record distinguishes WoW policy uncertainty, the bounded native-source
audit, signature/reputation status and the exact-hash local Defender scan of
Workspace Test 2. It makes no claim of Blizzard approval or Warden clearance.

## Download only from official sources

Obtain the Offhand Companion from the project's official GitHub Releases page:

https://github.com/N4UX-GIT/Offhand-DualMonitor/releases

Do not bypass a browser, antivirus, or SmartScreen warning for an executable
obtained from another source. Official releases provide the source code,
and a SHA-256 checksum file. A release built by GitHub Actions may additionally
provide a build-provenance attestation when its release notes explicitly say so.

The latest portable Windows build compatible with addon Beta 51 is **2.1.9-beta.9**. Verify the ZIP or executable with `checksums-companion-v2.1.9-beta.9-sha256.txt` from the same release. The portable build is unsigned. [Companion Beta 9 release and checksums](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.9)

## Verify a release

In PowerShell, calculate the downloaded executable's SHA-256 digest:

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\Offhand.exe
```

Compare the complete digest with the `Offhand.exe` entry in the checksum file
on the same release page. A mismatch means the file must not be run.

The executable stored in a source checkout is a convenience build and may have
a different hash because .NET Framework compiler metadata changes between
builds. The executable attached to the GitHub release is canonical. Release
packaging builds it once, reuses those exact bytes in every archive, and records
that hash in the release checksum file.

If the release notes identify the artifact as a GitHub Actions build, use GitHub
CLI to verify its attestation:

```powershell
gh attestation verify .\Offhand.exe --repo N4UX-GIT/Offhand-DualMonitor
```

An attestation proves build provenance and integrity; it is not an antivirus
verdict or an Authenticode publisher signature. A locally compiled release may
have an official checksum without an attestation.

## Historical Beta 20 security review

The following review covers the **Offhand Companion v2.1.2 Beta 20** ZIP.
The [Windows Companion 2.1.9-beta.4 release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.4)
provides the portable build and checksums paired with addon Beta 44 r2.

Archived Beta 20 ZIP:

https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/v2.1.2-beta.20/Offhand-Companion.zip

Canonical SHA-256 digests:

- `Offhand.exe`: `81EECE9430885CEAC178A44A42429854524279072305F9F94EE62E7CCD620CCB`
- `Offhand-Companion.zip`: `C726444612DD740BE3F923B83704D155E21BC017F7C5FE245379B19DBECC76E3`

The Beta 20 candidate received a clean local Microsoft Defender custom scan.
Microsoft Security Intelligence subsequently reviewed the exact canonical ZIP
under submission
[`ee73ae7c-cd58-4824-bfe5-647ff24c8251`](https://www.microsoft.com/en-us/wdsi/submission/ee73ae7c-cd58-4824-bfe5-647ff24c8251).
On 2026-10-09, its analyst response stated that Microsoft found no positive
detection and no telemetry indicators for the submitted file and would close
the submission with no further action. The portal's status fields may lag the
analyst response while the case closes.

This result applies only to the exact Beta 20 ZIP hash above. GitHub release
provenance and the published checksum file should still be verified.

Earlier Beta 18 review records remain available for historical verification:

- https://www.microsoft.com/en-us/wdsi/submission/5520a8b4-e4fa-44a1-aa61-09a9e8078998
- https://www.microsoft.com/en-us/wdsi/submission/c874681f-5e6e-4c5f-9984-354dc76f85c0
- https://www.microsoft.com/en-us/wdsi/submission/ef82d479-bd24-42ab-b4c0-beaee069f869

These determinations apply to the submitted file hashes. They do not transfer
automatically to a rebuilt executable or newly generated archive, and they do
not replace checksum verification or independent review of the source.

## Background Studio media-package security

The unofficial Workspace Test 2 offline Studio additionally supports a bounded
schema 3 library. Its optional second image is
`Textures/Background2.tga`; the package remains declarative and contains no Lua
or native executable. One or two images share the existing aggregate texture
budget. The Test 2 importer validates image IDs, dimensions, presentation
settings and exact manifest/file parity before regeneration. This does not
imply that the deployed public website has been updated with library support.

The official [Background Studio](https://offhandwow.com/background-studio.html)
processes PNG, JPEG, and WebP files in browser memory. The selected image is
not submitted to Offhand. The Studio page applies a restrictive Content
Security Policy which blocks script-initiated network connections, form
submissions, plugins, frames, workers, and media loads outside the narrow set
needed by the page.

Current schema 2 media ZIPs contain exactly four files:

- `Offhand_UserMedia.toc`, containing declarative presentation metadata.
- `BackgroundRecipe.json`, used only when reopening the package in the Studio.
- `README.txt`.
- `Textures/Background.tga`.

They contain no Lua, EXE, DLL, installer, macro, service, update client, or
network code. Offhand reads the TOC metadata without loading the media addon as
executable code and rejects unsupported schemas, malformed dimensions,
non-power-of-two textures, invalid fit values, and out-of-range presentation
values.

The Studio's **Update package** path reads ZIP data in memory and does not
extract or execute it. It accepts only the current four-file layout or the
older five-file Studio layout, enforces compressed, uncompressed, per-entry,
and entry-count limits, and rejects unsafe paths, duplicate or unexpected
files, encryption, compression, links, comments, extra fields, hidden local
records, inconsistent headers, and CRC failures. An older schema 1
`Background.lua` can be read only for conversion and is discarded when the
replacement schema 2 package is generated.

Do not install a media ZIP received from another person directly. Any archive
can be modified after generation, including its TOC. Open it through the
official Studio, review the preview, and generate a clean code-free replacement
before installing it. Antivirus software may still scan or flag any archive;
do not bypass a security warning merely because a filename resembles an
Offhand package.

## Beta 19 review scope

On 2026-10-07, the maintainer confirmed Microsoft Security Intelligence also
completed review of the final Beta 19 executable and minimal archive without
retaining a malware detection:

- `Offhand.exe` SHA-256:
  `89C065D28D5EB37A3CCBF868DA006C64E7FD403A50417E8799806DF92E46BF52`
- `Offhand-Companion.zip` SHA-256:
  `83EEDFE4DFE96EA4A34E6414E55797CAD4E02181604DAAA2F6E6B3EC57F1576B`

These results apply only to those exact bytes. Rebuilt executables or regenerated
archives do not inherit the determination unless their SHA-256 remains identical.

Microsoft Edge may still describe the standalone unsigned executable as
**"isn't commonly downloaded."** That is a SmartScreen application-reputation
notice, not a Microsoft Defender malware detection. Prefer the official ZIP and
verify its checksum. A message such as **"Virus detected"**, a named malware
detection, or a checksum mismatch is different: stop, retain the exact URL and
hash for investigation, and do not advise users to disable security software.

## What the Companion does

The Windows Companion is a small .NET Framework application. Its source is in
`Companion/Source/Program.cs`, with the build script and manifest alongside it
in the public repository. The end-user `Offhand-Companion.zip` intentionally
contains only `Offhand.exe`, a quick-start/security `README.txt`, and `LICENSE`;
development source and scripts are distributed through the repository and
GitHub's source archives rather than mixed into the runtime package.

It performs the following operations:

- Enumerates known World of Warcraft processes and their visible top-level
  windows.
- Changes the selected WoW window's border style, position, dimensions, and
  clipping region across the displays selected by the user.
- Reads the connected displays' Windows device names and rectangles so an
  explicit Mainhand/workspace selection survives display reordering and fails
  safely when a saved display is disconnected.
- Shows temporary, click-through display-identification overlays only when the
  user clicks **Identify Displays**.
- Reads Offhand's installation markers and, for Forever recovery, reads the
  newest valid Offhand SavedVariables only while WoW is fully closed.
- Writes preferences to `%LOCALAPPDATA%\Offhand\OffhandConfig.ini`.
- Generates `Core\ForeverState.lua` and its backup inside the detected Offhand
  installation when the guarded Forever recovery bridge is needed.
- Generates `Core\CompanionTopology.lua` inside the detected Offhand
  installation when spanning. It contains only selected display device names,
  normalized rectangles, dimensions, mode, and generation time; it contains no
  gameplay, account, character, or chat data.
- Makes one HTTPS request to the official GitHub Releases API only when the user
  clicks **Check for Updates**. It opens the official release page only after an
  update is found and the user confirms.

The application requests ordinary `asInvoker` privileges and does not request
administrator access. It does not install a service, configure startup
persistence, inspect process security tokens, inject code, read browser data,
collect telemetry, inspect chat or gameplay, or handle account credentials.

### Store availability checks in the 2.1.5 source

The Store build uses the Windows Store service to query update availability,
30 seconds after startup and at most once daily. It stores only the current
build, attempt time and result in a package-local cache, separately from layout
preferences. Errors, unavailable APIs and timeouts do not block window actions
or produce a popup. A passive Update available button opens the official Store
page when clicked. The Companion invokes no package download/install API and
does not restart itself. Portable and preview builds skip automatic Store checks.
The optional binding uses only OS WinRT metadata, the framework async adapter,
and the documented IInitializeWithWindow interface for the Companion's HWND.
It does not download or generate code. This is unpublished source behavior;
Store-associated acceptance and exact-build release scans remain separate gates.

## Why antivirus false positives can occur

Window-management utilities commonly enumerate processes, manipulate another
application's window, and remain in the notification area. Those legitimate
capabilities can overlap with broad heuristic or
machine-learning rules. A new or unsigned executable also lacks established
publisher and file reputation.

VirusTotal aggregates vendor verdicts and does not create or remove those
verdicts. Generic labels should be investigated, not ignored. The project will
publish checksums for each release, publish provenance for CI-built artifacts,
and submit stable release candidates directly to any vendors reporting a
suspected false positive.

## Build from source

From a repository checkout on Windows 10 or 11 with .NET Framework installed:

```powershell
cmd /c Companion\build.bat
```

The script invokes the Windows .NET Framework C# compiler directly and embeds
the application manifest and artwork stored in this repository. Review the
source and build script before compiling.

## Report a vulnerability

Please use GitHub's private vulnerability reporting flow rather than posting
exploit details in a public issue:

https://github.com/N4UX-GIT/Offhand-DualMonitor/security/advisories/new

Include the affected version, reproduction steps, impact, and any suggested
mitigation. Do not include World of Warcraft credentials, tokens, or unrelated
personal data.
