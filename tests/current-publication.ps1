param([Parameter(Mandatory = $true)][string]$CompanionPath)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$metadata = @{}
foreach ($line in Get-Content -LiteralPath (Join-Path $root 'Offhand.toc')) {
    if ($line -match '^## ([\w-]+):\s*(.*?)\s*$') { $metadata[$Matches[1]] = $Matches[2] }
}
function Get-ManifestVersion($versionKey, $releaseKey) {
    if (!$metadata[$versionKey] -or !$metadata.ContainsKey($releaseKey)) {
        throw "Missing $versionKey or $releaseKey in Offhand.toc"
    }
    return (@($metadata[$versionKey], $metadata[$releaseKey]) -ne '') -join '-'
}
$addon = Get-ManifestVersion 'Version' 'X-Offhand-Addon-Release'
$paired = Get-ManifestVersion 'X-Offhand-Companion-Version' 'X-Offhand-Companion-Release'
# Validate the independent Companion update without republishing the addon.
if ($paired -ne '2.1.9-beta.7') { throw "Review the addon pairing before packaging $paired." }
$companion = '2.1.9-beta.9'
# The packager checks ProductVersion, the portable ZIP inventory, and EXE parity
# across the standalone, portable and complete packages against this build.
& (Join-Path $root 'package.ps1') -Version $addon -CompanionChanged -UseExistingCompanion `
    -CompanionVersion $companion -CompanionBinaryPath (Resolve-Path -LiteralPath $CompanionPath).Path
& python (Join-Path $root 'scripts/verify-addon-archive.py') (Join-Path $root "dist/Offhand-v$addon.zip") `
    --revision HEAD --checksums (Join-Path $root 'dist/checksums-sha256.txt')
if ($LASTEXITCODE -ne 0) { throw 'Current addon publication differs from the checkout.' }
