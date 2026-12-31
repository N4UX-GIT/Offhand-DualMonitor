param(
    [Parameter(Mandatory = $true)][string]$CompanionPath,
    [ValidatePattern('\A[A-Za-z0-9][A-Za-z0-9._-]{0,47}\z')][string]$PrivateCandidateId
)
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
$companion = '2.1.9-beta.9'
if ($paired -ne $companion) { throw "Review the addon pairing before packaging $paired." }
# The development EXE is ahead of the public pairing. Only an explicit, labelled
# QA build may use this combination. Promotion retains the public version check.
$output = Join-Path $root 'dist'
$artifact = $addon
$packageOptions = @{}
$verifyOptions = @()
if ($PrivateCandidateId) {
    if ($addon -cne '2.1.5-beta.56') { throw "Review the private pairing for $addon." }
    $companion = '2.1.9-beta.11'
    $output = Join-Path $output "paired-$PrivateCandidateId"
    $artifact = "$addon-$PrivateCandidateId"
    $packageOptions.CandidateId = $PrivateCandidateId
    $verifyOptions = @('--candidate-id', $PrivateCandidateId)
}
# The packager checks ProductVersion, the portable ZIP inventory, and EXE parity
# across the standalone, portable and complete packages against this build.
& (Join-Path $root 'package.ps1') -Version $addon -CompanionChanged -UseExistingCompanion `
    -CompanionVersion $companion -CompanionBinaryPath (Resolve-Path -LiteralPath $CompanionPath).Path @packageOptions
& python (Join-Path $root 'scripts/verify-addon-archive.py') (Join-Path $output "Offhand-v$artifact.zip") `
    --revision HEAD --checksums (Join-Path $output 'checksums-sha256.txt') @verifyOptions
if ($LASTEXITCODE -ne 0) { throw 'Current addon publication differs from the checkout.' }
& python (Join-Path $root 'tests/paired-archives.py') $output $addon $companion $CompanionPath @verifyOptions
if ($LASTEXITCODE -ne 0) { throw 'Paired archive verification failed.' }
