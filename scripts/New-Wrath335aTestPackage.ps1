param(
    [string]$Version,
    [ValidatePattern('\A[A-Za-z0-9][A-Za-z0-9._-]{0,47}\z')]
    [string]$CandidateId
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = Split-Path -Parent $PSScriptRoot
$manifest = Join-Path $root 'Offhand_Wrath335a.toc'
if (-not $Version) {
    $metadata = Get-Content -LiteralPath $manifest -Raw
    $addonVersion = [regex]::Match($metadata, '(?m)^## Version: (\S+)').Groups[1].Value
    $release = [regex]::Match($metadata, '(?m)^## X-Offhand-Addon-Release: (\S+)').Groups[1].Value
    if (-not $addonVersion -or -not $release) { throw 'Missing Wrath package version metadata.' }
    $suffix = if ($CandidateId) { $CandidateId } else { 'wotlk335a-test1' }
    $Version = "$addonVersion-$release-$suffix"
}
$dist = Join-Path $root "dist"
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("Offhand-wrath335a-" + [guid]::NewGuid().ToString())
$staging = Join-Path $tempRoot "Offhand"
$archivePath = Join-Path $dist ("Offhand-v" + $Version + ".zip")
$checksumPath = Join-Path $dist ("checksums-v" + $Version + "-sha256.txt")

New-Item -ItemType Directory -Path $staging -Force | Out-Null
New-Item -ItemType Directory -Path $dist -Force | Out-Null

$tocPath = Join-Path $staging "Offhand.toc"
Copy-Item -LiteralPath $manifest -Destination $tocPath
if ($CandidateId) {
    $content = [IO.File]::ReadAllText($tocPath)
    $titlePattern = [regex]::new('(?m)^(## Title:[^\r\n]*)(\r?\n)')
    if ($content -match '(?m)^## X-Offhand-(Candidate|Test-Build):' -or $titlePattern.Matches($content).Count -ne 1) {
        throw 'Expected one Wrath title and no existing candidate marker.'
    }
    $content = $titlePattern.Replace($content, ('$1 [QA ' + $CandidateId + ']$2## X-Offhand-Candidate: ' + $CandidateId + '$2'))
    [IO.File]::WriteAllText($tocPath, $content, [Text.UTF8Encoding]::new($false))
}
foreach ($directory in @("Core", "Locales", "UI")) {
    Copy-Item -LiteralPath (Join-Path $root $directory) -Destination $staging -Recurse
}
if (Test-Path -LiteralPath (Join-Path $root "Bridges") -PathType Container) {
    Get-ChildItem -LiteralPath (Join-Path $root "Bridges") -Filter "*.lua" -File -Recurse | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length).TrimStart('\', '/')
        $dest = Join-Path $staging $rel
        $destDir = Split-Path -Parent $dest
        if (-not (Test-Path -LiteralPath $destDir -PathType Container)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
    }
}

$media = Join-Path $staging "Media"
New-Item -ItemType Directory -Path $media -Force | Out-Null
Copy-Item -Path (Join-Path $root "Media\*.blp") -Destination $media

foreach ($file in @("Bindings.xml", "LICENSE", "README.md", "CHANGELOG.md")) {
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $staging
}
$docs = Join-Path $staging "docs"
New-Item -ItemType Directory -Path $docs -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $root "docs\WOTLK-335A-TESTING.md") -Destination $docs

$tocLines = Get-Content -LiteralPath $tocPath
if ($tocLines[0].Trim() -ne "## Interface: 30300") {
    throw "The staged legacy manifest is not exclusively Interface 30300."
}

$runtimeEntries = $tocLines | ForEach-Object { $_.Trim() } |
    Where-Object { $_ -and -not $_.StartsWith("#") }
foreach ($entry in $runtimeEntries) {
    $target = Join-Path $staging ($entry -replace '/', '\')
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
        throw "Staged TOC entry is missing: $target"
    }
}

$luaCompiler = Get-Command luac -ErrorAction SilentlyContinue
if ($luaCompiler) {
    foreach ($entry in $runtimeEntries | Where-Object { $_ -like '*.lua' }) {
        & $luaCompiler.Source -p (Join-Path $staging ($entry -replace '/', '\'))
        if ($LASTEXITCODE -ne 0) { throw "Lua 5.1 syntax failed: $entry" }
    }
}

if (Test-Path -LiteralPath $archivePath) {
    throw "Refusing to overwrite existing test package: $archivePath"
}

$base = $tempRoot.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
$archive = [IO.Compression.ZipFile]::Open($archivePath, [IO.Compression.ZipArchiveMode]::Create)
try {
    Get-ChildItem -LiteralPath $staging -File -Recurse | Sort-Object FullName | ForEach-Object {
        $entryName = $_.FullName.Substring($base.Length).Replace('\', '/')
        $entry = $archive.CreateEntry($entryName, [IO.Compression.CompressionLevel]::Optimal)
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

$validationArchive = [IO.Compression.ZipFile]::OpenRead($archivePath)
try {
    $names = @($validationArchive.Entries | ForEach-Object { $_.FullName })
    if ($names -notcontains "Offhand/Offhand.toc") {
        throw "Archive is missing Offhand/Offhand.toc."
    }
    if ($names | Where-Object { -not $_.StartsWith("Offhand/") -or $_.Contains('\') }) {
        throw "Archive contains an invalid root or non-portable path."
    }
    if ($names | Where-Object { $_ -match '(^|/)(tests|\.git|dist)/' }) {
        throw "Archive contains development-only files."
    }

    $tocEntry = $validationArchive.GetEntry("Offhand/Offhand.toc")
    $reader = New-Object IO.StreamReader($tocEntry.Open())
    try {
        $firstLine = $reader.ReadLine()
    } finally {
        $reader.Dispose()
    }
    if ($firstLine -ne "## Interface: 30300") {
        throw "Packaged manifest does not target Interface 30300 exclusively."
    }
} finally {
    $validationArchive.Dispose()
}

$hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash
"$hash  $([IO.Path]::GetFileName($archivePath))" |
    Set-Content -LiteralPath $checksumPath -Encoding UTF8

Write-Output "Package=$archivePath"
Write-Output "SHA256=$hash"
Write-Output "Checksum=$checksumPath"
Write-Output "Staging=$tempRoot"
