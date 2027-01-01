<#
.SYNOPSIS
    Packages the Offhand addon with the frozen Beta 20 Companion unless an
    intentional Companion update is explicitly requested.
#>
param(
    [string]$Version = "2.1.5-beta.28",
    [switch]$AddonOnly,
    [switch]$CompanionChanged,
    [switch]$UseExistingCompanion,
    [ValidatePattern('\A\d+\.\d+\.\d+(?:-beta\.\d+)?\z')]
    [string]$CompanionVersion,
    [string]$CompanionBinaryPath,
    [string]$ExpectedCompanionSha256,
    [string]$ExpectedCompanionArchiveSha256,
    [string]$ExistingCompanionArchivePath,
    [ValidatePattern('\A[A-Za-z0-9][A-Za-z0-9._-]{0,47}\z')]
    [string]$CandidateId
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function New-PortableZip {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDirectory,
        [Parameter(Mandatory = $true)][string]$DestinationPath,
        [switch]$IncludeRootDirectory
    )

    $source = (Resolve-Path -LiteralPath $SourceDirectory).Path.TrimEnd('\', '/')
    $relativeBase = if ($IncludeRootDirectory) {
        Split-Path -Parent $source
    } else {
        $source
    }
    $relativeBase = $relativeBase.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar

    if (Test-Path -LiteralPath $DestinationPath) {
        Remove-Item -LiteralPath $DestinationPath -Force
    }

    $archive = [IO.Compression.ZipFile]::Open(
        $DestinationPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        Get-ChildItem -LiteralPath $source -File -Recurse | Sort-Object FullName | ForEach-Object {
            $entryName = $_.FullName.Substring($relativeBase.Length).Replace('\', '/')
            $entry = $archive.CreateEntry(
                $entryName, [IO.Compression.CompressionLevel]::Optimal)
            # Stable timestamps make security-vendor submissions byte-identical
            # to CI archives produced later from the same reviewed source.
            $entry.LastWriteTime = [DateTimeOffset]::Parse('2026-01-01T00:00:00Z')
            $inputStream = [IO.File]::OpenRead($_.FullName)
            $outputStream = $entry.Open()
            try {
                $inputStream.CopyTo($outputStream)
            } finally {
                $outputStream.Dispose()
                $inputStream.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }

    $validationArchive = [IO.Compression.ZipFile]::OpenRead($DestinationPath)
    try {
        $invalidEntry = $validationArchive.Entries |
            Where-Object { $_.FullName.Contains('\') } |
            Select-Object -First 1
        if ($invalidEntry) {
            throw "ZIP contains a non-portable backslash entry: $($invalidEntry.FullName)"
        }
    } finally {
        $validationArchive.Dispose()
    }
}

$rootDir = $PSScriptRoot
$distDir = Join-Path $rootDir "dist"
$addonArtifactVersion = $Version
if ($CandidateId) {
    if ($AddonOnly) {
        $distDir = Join-Path $distDir $CandidateId
    } else {
        if (!$CompanionChanged -or !$UseExistingCompanion -or !$CompanionVersion -or !$CompanionBinaryPath -or
                $ExistingCompanionArchivePath -or $Version -notmatch '^\d+\.\d+\.\d+(?:-beta\.\d+)?$') {
            throw 'Paired QA requires an explicit versioned, prebuilt Companion and a fresh portable archive.'
        }
        # Never overwrite an addon-only test run, its receipts or a public bundle.
        $distDir = Join-Path $distDir "paired-$CandidateId"
        if (Test-Path -LiteralPath $distDir) { throw "Choose a fresh paired QA directory. $distDir already exists." }
    }
    $addonArtifactVersion = "$Version-$CandidateId"
}
if ($Version -eq '2.1.5-beta.56') {
    $paired = '2.1.9-beta.11'
    foreach ($name in 'Offhand','Offhand_Classic','Offhand_Forever','Offhand_Mainline','Offhand_Vanilla','Offhand_Wrath335a') {
        $toc = Get-Content -LiteralPath (Join-Path $rootDir "$name.toc") -Raw -ErrorAction Stop
        $base = [regex]::Match($toc, '(?m)^## X-Offhand-Companion-Version:[ \t]*(\S+)').Groups[1].Value
        $channel = [regex]::Match($toc, '(?m)^## X-Offhand-Companion-Release:[ \t]*(\S+)').Groups[1].Value
        if ("$base-$channel" -cne $paired) { throw "$name.toc must pair with Companion $paired." }
    }
    if (!$AddonOnly -and $CompanionVersion -cne $paired) {
        throw "Beta 56 requires Companion $paired."
    }
}
$tempDir = Join-Path ([IO.Path]::GetTempPath()) ("Offhand-package-" + [guid]::NewGuid().ToString())
$stepTotal = 5
if ($AddonOnly) { $stepTotal = 3 }

Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "  Offhand Release Packager v$Version" -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan

# The frozen Beta 20 executable is the default Companion for every addon-only
# release. A new Companion build must be explicitly requested.
$frozenCompanionTag = "v2.1.2-beta.20"
$frozenCompanionSha256 = "81EECE9430885CEAC178A44A42429854524279072305F9F94EE62E7CCD620CCB"
$companionExe = Join-Path $rootDir "Companion\Offhand.exe"
if ($CompanionVersion -and -not $CompanionChanged) {
    throw '-CompanionVersion requires -CompanionChanged.'
}
if ($CompanionBinaryPath) {
    if (-not ($CompanionChanged -and $UseExistingCompanion)) {
        throw '-CompanionBinaryPath requires -CompanionChanged and -UseExistingCompanion.'
    }
    $companionExe = (Resolve-Path -LiteralPath $CompanionBinaryPath).Path
}
if ($CompanionChanged -and $AddonOnly) {
    throw "-CompanionChanged cannot be combined with -AddonOnly."
}

if ($CompanionChanged -and -not $UseExistingCompanion) {
    Write-Host "
[1/$stepTotal] Companion change explicitly requested; compiling executable..." -ForegroundColor Yellow
    if ($CompanionVersion) {
        # Build a paired candidate without replacing the frozen public executable.
        New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
        $companionExe = Join-Path $tempDir 'Offhand.exe'
    }
    & (Join-Path $rootDir "Companion\build.bat") $companionExe
    if ($LASTEXITCODE -ne 0) {
        throw "Companion build failed. Close a running companion if it locks the executable, then retry."
    }
} elseif ($AddonOnly) {
    Write-Host "
[1/$stepTotal] Addon-only mode: preserving the accepted Companion binary." -ForegroundColor Yellow
} elseif ($CompanionChanged) {
    Write-Host "
[1/$stepTotal] Companion change explicitly requested; using the prebuilt executable." -ForegroundColor Yellow
} else {
    Write-Host "
[1/$stepTotal] Using frozen Companion $frozenCompanionTag." -ForegroundColor Yellow
}

if (-not $AddonOnly -and -not (Test-Path -LiteralPath $companionExe -PathType Leaf)) {
    throw "Canonical Companion executable is missing: $companionExe"
}
if ($CompanionVersion) {
    $productVersion = [Diagnostics.FileVersionInfo]::GetVersionInfo($companionExe).ProductVersion
    if ($productVersion -cne $CompanionVersion) {
        throw "Companion product version $productVersion does not match $CompanionVersion."
    }
}

if ($CompanionVersion -and $Version -match '^(\d+\.\d+\.\d+)-beta\.(\d+)$') {
    $expectedHeading = "# Offhand $($Matches[1]) Beta $($Matches[2])"
    $heading = Get-Content -LiteralPath (Join-Path $rootDir 'RELEASE_NOTES.md') -Encoding UTF8 -TotalCount 1
    if ($heading -cne $expectedHeading) { throw "Bundle release notes must start with $expectedHeading." }
}

if (-not $AddonOnly -and -not [string]::IsNullOrWhiteSpace($ExpectedCompanionSha256)) {
    $actualExpectedCompanionHash = (Get-FileHash -LiteralPath $companionExe -Algorithm SHA256).Hash
    if ($actualExpectedCompanionHash -ne $ExpectedCompanionSha256.ToUpperInvariant()) {
        throw "Canonical Companion hash $actualExpectedCompanionHash does not match expected $($ExpectedCompanionSha256.ToUpperInvariant())."
    }
}

if (-not $AddonOnly -and -not $CompanionChanged) {
    $actualCompanionHash = (Get-FileHash -LiteralPath $companionExe -Algorithm SHA256).Hash
    if ($actualCompanionHash -ne $frozenCompanionSha256) {
        throw "Addon-only releases require the published $frozenCompanionTag Companion (SHA-256 $frozenCompanionSha256), but $companionExe is $actualCompanionHash. Run scripts\Restore-FrozenCompanion.ps1 or use -CompanionChanged only when the Companion itself was intentionally updated."
    }
}

# 2. Reset dist directory
Write-Host "
[2/$stepTotal] Initializing output directory: $distDir" -ForegroundColor Yellow
New-Item -ItemType Directory -Path $distDir -Force | Out-Null
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
if (-not $CompanionChanged -and -not $CandidateId) {
    # Prevent old locally generated Companion artifacts from being mistaken for
    # outputs of an addon-only release.
    $staleCompanionArtifacts = @(
        (Join-Path $distDir "Offhand-Companion.zip"),
        (Join-Path $distDir "Offhand.exe")
    )
    $staleCompanionArtifacts += @(Get-ChildItem -LiteralPath $distDir -Filter "Offhand-Companion-v*.zip" -File -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
    foreach ($staleCompanionArtifact in $staleCompanionArtifacts) {
        if (Test-Path -LiteralPath $staleCompanionArtifact) {
            Remove-Item -LiteralPath $staleCompanionArtifact -Force
        }
    }
}

# 3. Package In-Game Addon for CurseForge / Wago
Write-Host "
[3/$stepTotal] Packaging In-Game Addon (Offhand-v$addonArtifactVersion.zip)..." -ForegroundColor Yellow
$addonStaging = Join-Path $tempDir "Offhand"
New-Item -ItemType Directory -Path $addonStaging -Force | Out-Null

# Copy root addon files
Copy-Item (Join-Path $rootDir "Offhand.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Offhand_Mainline.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Offhand_Vanilla.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Offhand_Classic.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Offhand_Forever.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Offhand_Wrath335a.toc") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "Bindings.xml") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "LICENSE") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "README.md") -Destination $addonStaging
Copy-Item (Join-Path $rootDir "CHANGELOG.md") -Destination $addonStaging

if ($CandidateId) {
    $titlePattern = [regex]::new('(?m)^(## Title:[^\r\n]*)(\r?\n)')
    $utf8 = New-Object Text.UTF8Encoding($false)
    foreach ($manifest in Get-ChildItem -LiteralPath $addonStaging -Filter 'Offhand*.toc' -File) {
        $content = [IO.File]::ReadAllText($manifest.FullName)
        if ($content -match '(?m)^## X-Offhand-(Candidate|Test-Build):' -or $titlePattern.Matches($content).Count -ne 1) {
            throw "Expected one title and no candidate marker in $($manifest.Name)."
        }
        $content = $titlePattern.Replace($content, {
            param($match)
            $newline = $match.Groups[2].Value
            return $match.Groups[1].Value + " [QA $CandidateId]" + $newline +
                "## X-Offhand-Candidate: $CandidateId" + $newline
        })
        [IO.File]::WriteAllText($manifest.FullName, $content, $utf8)
    }
}

# Copy addon directories
Copy-Item (Join-Path $rootDir "Core") -Destination $addonStaging -Recurse
$coverageFile = Join-Path $addonStaging 'Core/CompanionWindowCoverage.lua'
$coverageSource = ([IO.File]::ReadAllText($coverageFile) -replace '(?m)^\s*--[^\r\n]*', '').Trim()
if ($coverageSource -ne 'OffhandCompanionWindowCoverage = nil') {
    throw 'The packaged window coverage file must contain only the empty measurement placeholder.'
}
Copy-Item (Join-Path $rootDir "Locales") -Destination $addonStaging -Recurse
Copy-Item (Join-Path $rootDir "UI") -Destination $addonStaging -Recurse
if (Test-Path -LiteralPath (Join-Path $rootDir "Bridges") -PathType Container) {
    $bridgesRoot = Join-Path $rootDir "Bridges"
    Get-ChildItem -LiteralPath $bridgesRoot -Filter "*.lua" -File -Recurse | ForEach-Object {
        $rel = $_.FullName.Substring($rootDir.Length).TrimStart('\', '/')
        $dest = Join-Path $addonStaging $rel
        $destDir = Split-Path -Parent $dest
        if (-not (Test-Path -LiteralPath $destDir -PathType Container)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
    }
}

# Copy Media but ONLY .blp files!
$mediaStaging = Join-Path $addonStaging "Media"
New-Item -ItemType Directory -Path $mediaStaging -Force | Out-Null
Copy-Item (Join-Path $rootDir "Media\*.blp") -Destination $mediaStaging -Force

$addonZip = Join-Path $distDir "Offhand-v$addonArtifactVersion.zip"
New-PortableZip -SourceDirectory $addonStaging -DestinationPath $addonZip -IncludeRootDirectory
Write-Host "  -> Created: $addonZip" -ForegroundColor Green

if ($AddonOnly) {
    $checksumFile = Join-Path $distDir "checksums-addon-v$addonArtifactVersion-sha256.txt"
    $hash = (Get-FileHash -Path $addonZip -Algorithm SHA256).Hash
    $checksumLine = "$hash  $([IO.Path]::GetFileName($addonZip))"
    $checksumLine | Set-Content -Path $checksumFile -Encoding UTF8

    if ($CandidateId) {
        Write-Host "Private QA artifact ready (candidate $CandidateId)." -ForegroundColor Cyan
    } else {
        Write-Host "CurseForge Beta artifact ready:" -ForegroundColor Cyan
    }
    Write-Host "  $checksumLine" -ForegroundColor White
    Write-Host "  $checksumFile" -ForegroundColor White
    Write-Host "
===================================================" -ForegroundColor Green
    Write-Host "  Addon-only packaging complete successfully!" -ForegroundColor Green
    Write-Host "===================================================" -ForegroundColor Green
    return
}

# 4. Companion-only artifacts exist only for an intentional Companion update.
# Keep the Companion version in the filename so downloads, security reports,
# and checksums remain attributable after later addon-only releases.
$portableVersion = if ($CompanionVersion) { $CompanionVersion } else { $Version }
$companionArchiveName = "Offhand-Companion-v$portableVersion.zip"
$portableLabel = $portableVersion
if ($CandidateId) {
    $companionArchiveName = "Offhand-Companion-v$portableVersion-$CandidateId.zip"
    $portableLabel = "$portableVersion (private QA $CandidateId)"
}
$compZip = Join-Path $distDir $companionArchiveName
$standaloneExe = Join-Path $distDir "Offhand.exe"
if ($CompanionChanged) {
    Write-Host "
[4/5] Packaging updated Desktop Companion ($companionArchiveName)..." -ForegroundColor Yellow
    if (-not [string]::IsNullOrWhiteSpace($ExistingCompanionArchivePath)) {
        $sourceArchive = if ([IO.Path]::IsPathRooted($ExistingCompanionArchivePath)) {
            $ExistingCompanionArchivePath
        } else {
            Join-Path $rootDir $ExistingCompanionArchivePath
        }
        if (-not (Test-Path -LiteralPath $sourceArchive -PathType Leaf)) {
            throw "Reviewed Companion archive is missing: $sourceArchive"
        }
        Copy-Item -LiteralPath $sourceArchive -Destination $compZip -Force
    } else {
        $compStaging = Join-Path $tempDir "Offhand-Companion"
        New-Item -ItemType Directory -Path $compStaging -Force | Out-Null

        Copy-Item -LiteralPath $companionExe -Destination (Join-Path $compStaging 'Offhand.exe')
        # Preserve the exact reviewed Companion license bytes independent of Git's
        # checkout settings: UTF-8 BOM, LF internally, and one final CRLF.
        $licenseText = (Get-Content -LiteralPath (Join-Path $rootDir "Companion\LICENSE") -Raw) -replace "`r`n", "`n"
        $licenseText = $licenseText.TrimEnd("`r", "`n") + "`r`n"
        [IO.File]::WriteAllText(
            (Join-Path $compStaging "LICENSE"),
            $licenseText,
            (New-Object Text.UTF8Encoding($true)))
        $portableReadmeTemplate = Get-Content -LiteralPath (Join-Path $rootDir "Companion\PORTABLE-README.txt") -Raw -Encoding UTF8
        $candidateCompanionHash = (Get-FileHash -LiteralPath $companionExe -Algorithm SHA256).Hash
        $portableReadme = $portableReadmeTemplate.Replace('{{VERSION}}', $portableLabel).Replace(
            '{{EXE_SHA256}}', $candidateCompanionHash)
        [IO.File]::WriteAllText(
            (Join-Path $compStaging "README.txt"),
            $portableReadme,
            (New-Object Text.UTF8Encoding($false)))

        New-PortableZip -SourceDirectory $compStaging -DestinationPath $compZip
    }
    if (-not [string]::IsNullOrWhiteSpace($ExpectedCompanionArchiveSha256)) {
        $actualExpectedArchiveHash = (Get-FileHash -LiteralPath $compZip -Algorithm SHA256).Hash
        if ($actualExpectedArchiveHash -ne $ExpectedCompanionArchiveSha256.ToUpperInvariant()) {
            throw "Companion archive hash $actualExpectedArchiveHash does not match expected $($ExpectedCompanionArchiveSha256.ToUpperInvariant())."
        }
    }
    $portableArchive = [IO.Compression.ZipFile]::OpenRead($compZip)
    try {
        $expectedEntries = @('LICENSE', 'Offhand.exe', 'README.txt')
        $actualEntries = @($portableArchive.Entries | ForEach-Object FullName | Sort-Object)
        if (($actualEntries -join "`n") -ne ($expectedEntries -join "`n")) {
            throw "Companion archive must contain only LICENSE, Offhand.exe, and README.txt; found: $($actualEntries -join ', ')"
        }
    } finally {
        $portableArchive.Dispose()
    }
    if ([IO.Path]::GetFullPath($companionExe) -ne [IO.Path]::GetFullPath($standaloneExe)) {
        Copy-Item -LiteralPath $companionExe -Destination $standaloneExe
    }
    Write-Host "  -> Created: $compZip" -ForegroundColor Green
    Write-Host "  -> Created standalone executable: $standaloneExe" -ForegroundColor Green
} else {
    Write-Host "
[4/5] Skipping Companion-only artifacts; $frozenCompanionTag remains canonical." -ForegroundColor Yellow
}


# 5. Package Complete Bundle for GitHub Releases (Addon + Companion)
Write-Host "\n[5/5] Packaging Complete Bundle (Offhand-Complete-v$addonArtifactVersion.zip)..." -ForegroundColor Yellow
$bundleStaging = Join-Path $tempDir "Offhand-Bundle"
New-Item -ItemType Directory -Path $bundleStaging -Force | Out-Null

Copy-Item $addonStaging -Destination (Join-Path $bundleStaging "Offhand") -Recurse
Copy-Item $companionExe -Destination (Join-Path $bundleStaging "Offhand.exe")
Copy-Item (Join-Path $rootDir "README.md") -Destination $bundleStaging
Copy-Item (Join-Path $rootDir "SECURITY.md") -Destination $bundleStaging
$bundleCompanionDocs = Join-Path $bundleStaging "Companion"
New-Item -ItemType Directory -Path $bundleCompanionDocs -Force | Out-Null
Copy-Item (Join-Path $rootDir "Companion\Linux.md") -Destination $bundleCompanionDocs
if ($CompanionVersion) {
    $notes = Join-Path $rootDir 'RELEASE_NOTES.md'
    if ($CandidateId) {
        $warning = "> Private QA $CandidateId | Addon $Version | Companion $CompanionVersion. Use the included Offhand.exe. Do not distribute."
        foreach ($file in 'README.md', 'RELEASE_NOTES.md') {
            $text = [IO.File]::ReadAllText((Join-Path $rootDir $file))
            [IO.File]::WriteAllText((Join-Path $bundleStaging $file), "$warning`n`n$text", $utf8)
        }
    } else {
        Copy-Item -LiteralPath $notes -Destination $bundleStaging
    }
    $portableArchive = [IO.Compression.ZipFile]::OpenRead($compZip)
    try {
        foreach ($name in @('LICENSE', 'README.txt')) {
            [IO.Compression.ZipFileExtensions]::ExtractToFile(
                $portableArchive.GetEntry($name), (Join-Path $bundleCompanionDocs $name))
        }
    } finally {
        $portableArchive.Dispose()
    }
}

$bundleZip = Join-Path $distDir "Offhand-Complete-v$addonArtifactVersion.zip"
New-PortableZip -SourceDirectory $bundleStaging -DestinationPath $bundleZip
Write-Host "  -> Created: $bundleZip" -ForegroundColor Green

# Clean staging and generate SHA-256 Checksums
Write-Host "\nGenerating release checksums..." -ForegroundColor Yellow
Write-Host "Build staging retained for inspection: $tempDir"

$checksumFile = Join-Path $distDir "checksums-sha256.txt"
$artifactPaths = @($addonZip, $bundleZip)
if ($CompanionChanged) {
    $artifactPaths += @($compZip, $standaloneExe)
}
$distFiles = Get-Item -LiteralPath $artifactPaths

$checksumLines = foreach ($file in $distFiles) {
    $hash = (Get-FileHash -Path $file.FullName -Algorithm SHA256).Hash
    "$hash  $($file.Name)"
}
$checksumLines | Set-Content -Path $checksumFile -Encoding UTF8

$canonicalCompanionHash = (Get-FileHash -LiteralPath $companionExe -Algorithm SHA256).Hash
if ($CompanionChanged -and (Get-FileHash -LiteralPath $standaloneExe -Algorithm SHA256).Hash -ne $canonicalCompanionHash) {
    throw "Standalone release contains a different executable than the canonical Companion build."
}

$archiveChecks = @(@{ Path = $bundleZip; Entry = 'Offhand.exe'; Label = 'Complete archive' })
if ($CompanionChanged) {
    $archiveChecks += @{ Path = $compZip; Entry = 'Offhand.exe'; Label = 'Companion archive' }
}
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    foreach ($check in $archiveChecks) {
        $archive = [IO.Compression.ZipFile]::OpenRead($check.Path)
        try {
            $entry = $archive.GetEntry($check.Entry)
            if ($null -eq $entry) {
                throw "$($check.Label) is missing $($check.Entry)."
            }
            $stream = $entry.Open()
            try {
                $entryHash = [BitConverter]::ToString($sha256.ComputeHash($stream)).Replace('-', '')
            } finally {
                $stream.Dispose()
            }
            if ($entryHash -ne $canonicalCompanionHash) {
                throw "$($check.Label) contains a different executable than the canonical Companion build."
            }
        } finally {
            $archive.Dispose()
        }
    }
} finally {
    $sha256.Dispose()
}

Write-Host "  Canonical Companion SHA-256: $canonicalCompanionHash" -ForegroundColor White
if (-not $CompanionChanged) {
    Write-Host "  Companion policy: frozen at $frozenCompanionTag" -ForegroundColor White
}

if ($CandidateId) {
    Write-Host "Private QA artifacts in $distDir" -ForegroundColor Cyan
} else {
    Write-Host "Release Artifacts Ready in dist/:" -ForegroundColor Cyan
}
foreach ($line in $checksumLines) {
    Write-Host "  $line" -ForegroundColor White
}

Write-Host "
===================================================" -ForegroundColor Green
Write-Host "  Packaging complete successfully!" -ForegroundColor Green
Write-Host "===================================================" -ForegroundColor Green

