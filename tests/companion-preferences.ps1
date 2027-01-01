$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $compiler)) { throw 'C# compiler unavailable' }
$testExe = Join-Path ([IO.Path]::GetTempPath()) ('Offhand-preferences-' + [guid]::NewGuid().ToString() + '.exe')
$layoutTestExe = Join-Path ([IO.Path]::GetTempPath()) ('Offhand-layout-' + [guid]::NewGuid().ToString() + '.exe')
try {
    & $compiler /nologo /target:exe /main:Offhand.Companion.PreferencesTest "/out:$testExe" /r:System.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll (Join-Path $PSScriptRoot '..\Companion\Source\Program.cs') (Join-Path $PSScriptRoot '..\Companion\Source\LayoutDocument.cs') (Join-Path $PSScriptRoot '..\Companion\Source\WorkspaceLayoutService.cs') (Join-Path $PSScriptRoot 'CompanionPreferences.cs') (Join-Path $PSScriptRoot 'CompanionClientExecutableFixture.cs') (Join-Path $PSScriptRoot '..\Companion\Source\FlexibleWorkspaceEditor.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Companion test compilation failed' }
    & $testExe
    if ($LASTEXITCODE -ne 0) { throw 'Companion preference test failed' }

    & $compiler /nologo /target:exe /main:Offhand.Companion.LayoutTest "/out:$layoutTestExe" /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll (Join-Path $PSScriptRoot '..\Companion\Source\Program.cs') (Join-Path $PSScriptRoot '..\Companion\Source\LayoutDocument.cs') (Join-Path $PSScriptRoot '..\Companion\Source\WorkspaceLayoutService.cs') (Join-Path $PSScriptRoot 'CompanionLayout.cs') (Join-Path $PSScriptRoot '..\Companion\Source\FlexibleWorkspaceEditor.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Companion layout test compilation failed' }
    & $layoutTestExe
    if ($LASTEXITCODE -ne 0) { throw 'Companion scaled-layout test failed' }

    $source = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Companion\Source\Program.cs') -Raw
    $constructor = [regex]::Match(
        $source,
        'public CompanionForm\(\)\s*\{(?<body>.*?)\n\s*\}\s*\n\s*private void CheckForUpdates',
        [Text.RegularExpressions.RegexOptions]::Singleline).Groups['body'].Value
    if ($constructor -match 'CheckForUpdates') {
        throw 'Companion must not contact the update service during startup.'
    }
    if ($source -notmatch 'btnCheckUpdates\.Click.*CheckForUpdates') {
        throw 'Companion update checks must remain wired to an explicit user action.'
    }
    if ($source -notmatch 'Offhand-DualMonitor/releases\?per_page=30' -or
        $source -match 'Offhand-Companion/releases' -or
        $source -notmatch 'CompanionUpdatePolicy\.SelectLatest') {
        throw 'Companion update checks must use the official repository release list and channel policy.'
    }
    if ($source -notmatch 'AssemblyInformationalVersion\("2\.1\.9-beta\.11"\)' -or
        $source -notmatch 'AssemblyFileVersion\("2\.1\.9\.11"\)') {
        throw 'Companion binary metadata must identify the exact release build.'
    }
    $appManifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Companion\Source\app.manifest') -Raw
    if ($appManifest -notmatch '<assemblyIdentity version="2\.1\.9\.11" name="Offhand\.Companion\.App"/>') {
        throw 'Companion application manifest must identify the exact release build.'
    }
    $candidateBuilder = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\scripts\New-CompanionReleaseCandidate.ps1') -Raw
    if ($candidateBuilder -notmatch "FileVersion -ne '2\.1\.3\.10'") {
        throw 'Candidate packaging must accept the current reviewed file version.'
    }
    if ($source -match 'Process\.GetProcesses\(\)' -or
        $source -notmatch 'foreach \(string processName in WoWClientWindow\.ProcessNames\)(?s:.*?)Process\.GetProcessesByName\(processName\)') {
        throw 'Companion polling must query only the allowlisted WoW process names, not enumerate the full process table.'
    }
    if ($source -notmatch 'monitorTimer\.Interval = proc == null && !anyWoWProcess \? 5000 : 2000' -or
        $source -notmatch 'ShowHelpDialog\(\)(?s:.*?)SuspendUiPolling\(\)(?s:.*?)finally \{ ResumeUiPolling\(\); \}') {
        throw 'Companion polling must back off while WoW is absent and pause during modal Help interaction.'
    }
    if ($source -notmatch '!CompanionTopologyBridge\.TryWrite(?s:.*?)throw new IOException') {
        throw 'Companion must refuse to span when addon topology cannot be written.'
    }
    if ($source -notmatch 'SetForegroundWindow\(handle\)' -or
        $source -notmatch 'same privilege level') {
        throw 'Manual restore must return focus to WoW and border failures must explain privilege mismatches.'
    }
    if ($source -notmatch 'RenderResizeHandshake\.IntermediateBounds' -or
        $source -notmatch 'Render resize handshake applied; exact display bounds restored\.' -or
        $source -match 'SendMessage|PostMessage|ResizeBuffers|dxgi\.dll|d3d11\.dll|d3d12\.dll') {
        throw 'Render resync must use only ordinary SetWindowPos geometry changes without injected messages or renderer access.'
    }
    if ($source -notmatch 'private bool InvokeRestoreWindow\(bool manual\)(?s:.*?)return InvokeRestoreWindow\(manual, false\);' -or
        $source -notmatch 'InvokeRestoreWindow\(false, true\)') {
        throw 'Manual restore must use remembered pre-span bounds while missing-display recovery fills the surviving Mainhand.'
    }
    # Allow only the two safe handle types for file notification and process lifetime.
    $withoutSafeHandles = $source -creplace '\bMicrosoft\.Win32\.SafeHandles\.Safe(File|Process)Handle\b', ''
    if ($withoutSafeHandles -match 'Microsoft\.Win32|Registry\.(CurrentUser|LocalMachine)|OpenProcessToken|GetTokenInformation|TokenIntegrityLevel|advapi32\.dll|--minimized') {
        throw 'Companion must not configure startup persistence or inspect process security tokens.'
    }
    if ($source -notmatch 'TryRunAsOnlyInstance\(@"Local\\OffhandCompanion", @"Local\\OffhandCompanionDashboardPreview"' -or
        $source -notmatch 'Offhand Companion is already running') {
        throw 'Companion must prevent duplicate tray processes.'
    }
    if ($source -notmatch 'private RichTextBox logBox' -or
        $source -notmatch 'logBox = new RichTextBox(?s:.*?)WordWrap = true') {
        throw 'Companion activity log must remain a word-wrapped read-only text surface.'
    }
    if ($source -notmatch 'AutoScaleDimensions = new SizeF\(96F, 96F\)' -or
        $source -notmatch 'AutoScaleMode = AutoScaleMode\.Dpi' -or
        $source -notmatch 'FitDashboardToWorkingArea\(Screen.FromControl\(this\).WorkingArea\)' -or
        $source -notmatch 'AutoScroll = true') {
        throw 'Companion must scale its 96-DPI dashboard geometry linearly and remain scrollable at enlarged display scales.'
    }
    if ($source -notmatch 'AddLog\(Loc\.T\("Addon verification: "\) \+ status\.Reason\)') {
        throw 'The Activity Log must retain the complete client-specific addon verification diagnostic.'
    }
    if ($source -notmatch 'configLayout = CreateDashboardGrid' -or
        $source -notmatch 'configLeft = CreateDashboardColumn' -or
        $source -notmatch 'configRight = CreateDashboardColumn' -or
        $source -match 'RegisterHotKey|UnregisterHotKey|WM_HOTKEY|0x0312') {
        throw 'Companion configuration must use separate measured layout columns without restoring global hotkeys.'
    }
    if ($source -notmatch 'Text = Loc\.T\("Auto-span WoW on launch"\)') {
        throw 'Companion auto-span caption must remain concise enough for enlarged DPI layouts.'
    }
    $packager = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\package.ps1') -Raw
    if ($packager -match 'Companion\\Linux\.md.*-Destination \$compStaging' -or
        $packager -notmatch 'Companion\\Linux\.md.*-Destination \$bundleCompanionDocs') {
        throw 'Linux compatibility documentation must ship in the complete bundle, not the minimal Windows Companion archive.'
    }
    if ($packager -notmatch 'Companion\\PORTABLE-README\.txt' -or
        $packager -notmatch "expectedEntries = @\('LICENSE', 'Offhand\.exe', 'README\.txt'\)" -or
        $packager -match 'Companion\\build\.bat.*-Destination \$compStaging' -or
        $packager -match 'Companion\\Source.*-Destination \$compStaging') {
        throw 'The portable Companion archive must contain only the executable, generated quick-start README, and license.'
    }
    if ($packager -match 'Compress-Archive' -or $packager -notmatch 'New-PortableZip') {
        throw 'Release archives must use the portable ZIP writer rather than Windows backslash entry paths.'
    }
    if ($packager -notmatch 'Sort-Object FullName' -or
        $packager -notmatch "LastWriteTime = \[DateTimeOffset\]::Parse\('2026-01-01T00:00:00Z'\)") {
        throw 'Release archives must use deterministic entry order and timestamps.'
    }
    if ($packager -notmatch 'Copy-Item \(Join-Path \$rootDir "Offhand_Wrath335a\.toc"\) -Destination \$addonStaging') {
        throw 'Release archives must include the experimental WoW 3.3.5a manifest.'
    }
    if ($packager -match 'Offhand-Companion\.exe' -or
        $packager -notmatch 'bundleStaging "Offhand\.exe"') {
        throw 'Every shipped Companion executable, including the complete bundle, must be named Offhand.exe.'
    }
    if ($packager -notmatch '\[switch\]\$UseExistingCompanion' -or
        $packager -notmatch '\[switch\]\$CompanionChanged' -or
        $packager -notmatch '81EECE9430885CEAC178A44A42429854524279072305F9F94EE62E7CCD620CCB' -or
        $packager -notmatch '\[string\]\$ExpectedCompanionArchiveSha256' -or
        $packager -notmatch '\[string\]\$ExistingCompanionArchivePath' -or
        $packager -notmatch 'Companion archive hash.*does not match expected' -or
        $packager -notmatch 'Canonical Companion SHA-256' -or
        $packager -notmatch 'contains a different executable than the canonical Companion build') {
        throw 'Release packaging must freeze the Beta 20 candidate bytes and require an explicit Companion-change lane.'
    }
    $storeBuilder = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Companion\Store\Build-StorePackage.ps1') -Raw
    if ($storeBuilder -notmatch "\[string\]\`$PackageVersion = '2\.1\.800\.0'" -or
        $storeBuilder -notmatch '\[string\]\$CompanionPath' -or
        $storeBuilder -notmatch '\[string\]\$ExpectedCompanionSha256' -or
        $storeBuilder -notmatch 'Companion SHA-256 mismatch') {
        throw 'The Store package must use the prepared update version and enforce the exact selected executable hash.'
    }
    if ($source -notmatch 'GetCurrentPackageFullName' -or
        $source -notmatch 'StoreProductId = "9PL4PW84Q90W"' -or
        $source -notmatch 'StoreProductUri = "ms-windows-store://pdp/\?ProductId=" \+ StoreProductId' -or
        $source -notmatch 'if \(isStorePackage\)(?s:.*?)Process\.Start\(CompanionDistribution\.StoreProductUri\)(?s:.*?)return;(?s:.*?)Offhand-DualMonitor/releases\?per_page=30') {
        throw 'Companion update checks must route Store installs to Microsoft Store while portable builds retain GitHub release checks.'
    }
    $releaseWorkflow = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\.github\workflows\release.yml') -Raw
    if ($releaseWorkflow -notmatch 'Validate canonical Companion executable' -or
        $releaseWorkflow -notmatch 'Validate canonical Companion archive' -or
        $releaseWorkflow -notmatch 'COMPANION_RELEASE_TAG: v2\.1\.2-beta\.20' -or
        $releaseWorkflow -notmatch 'COMPANION_SOURCE_ARCHIVE_NAME: Offhand-Companion\.zip' -or
        $releaseWorkflow -notmatch 'COMPANION_ARCHIVE_NAME: Offhand-Companion-v2\.1\.2-beta\.20\.zip' -or
        $releaseWorkflow -notmatch 'COMPANION_SHA256: 81EECE9430885CEAC178A44A42429854524279072305F9F94EE62E7CCD620CCB' -or
        $releaseWorkflow -notmatch 'COMPANION_ARCHIVE_SHA256: C726444612DD740BE3F923B83704D155E21BC017F7C5FE245379B19DBECC76E3' -or
        $releaseWorkflow -notmatch "GetEntry\('Offhand\.exe'\)" -or
        $releaseWorkflow -notmatch 'ComputeHash\(\$stream\)' -or
        $releaseWorkflow -notmatch 'Restore frozen Beta 20 Companion' -or
        $releaseWorkflow -notmatch 'Attach frozen Beta 20 Companion assets' -or
        $releaseWorkflow -notmatch 'dist/Offhand-Companion-v\*\.zip' -or
        $releaseWorkflow -notmatch 'dist/Offhand\.exe' -or
        $releaseWorkflow -notmatch 'package\.ps1 -Version \$version -CompanionChanged -UseExistingCompanion' -or
        $releaseWorkflow -notmatch 'ExistingCompanionArchivePath "Companion\\Offhand-Companion\.zip"') {
        throw 'Release automation must validate and attach exact frozen Beta 20 assets without rebuilding the candidate executable.'
    }
    $packager = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\package.ps1') -Raw
    if ($packager -notmatch '\$portableVersion = if \(\$CompanionVersion\) \{ \$CompanionVersion \} else \{ \$Version \}' -or
        $packager -notmatch '\$companionArchiveName = "Offhand-Companion-v\$portableVersion\.zip"') {
        throw 'Companion release archives must include their exact version in the filename.'
    }
    $releaseBase = 'https://github.com/N4UX-GIT/Offhand-DualMonitor/releases'
    $publicPortable = '2.1.9-beta.11'
    $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Offhand.toc') -Raw
    $baseVersion = [regex]::Match($manifest, '(?m)^## X-Offhand-Companion-Version:\s*(\S+)').Groups[1].Value
    $channel = [regex]::Match($manifest, '(?m)^## X-Offhand-Companion-Release:\s*(\S+)').Groups[1].Value
    if (-not $baseVersion -or -not $channel) { throw 'Missing paired Companion version in Offhand.toc.' }
    if ("$baseVersion-$channel" -ne $publicPortable) { throw 'The addon must pair with the reviewed portable Companion.' }
    $preparedVersion = '2.1.9-beta.11'
    $releasePrep = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\docs\COMPANION-NEXT-RELEASE-PREPARATION.md') -Raw
    if (-not $releasePrep.Contains("Windows Companion $preparedVersion") -or
        -not $source.Contains("AssemblyInformationalVersion(`"$preparedVersion`")")) {
        throw 'The preparation notes and executable must identify the same Companion candidate.'
    }
    $deskRedirect = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Website\desk\index.html') -Raw
    if (-not $deskRedirect.Contains('rel="canonical" href="https://www.offhandwow.com/"') -or
        -not $deskRedirect.Contains('location.search + location.hash') -or $deskRedirect.Contains('/releases/')) {
        throw 'The former desk URL must forward setup links to the homepage rather than maintain a separate release link.'
    }
    $documentedVersions = @{ 'README.md' = $publicPortable; 'Website\index.html' = $publicPortable; 'Website\companion.html' = $publicPortable }
    foreach ($relativePath in $documentedVersions.Keys) {
        $publicSurface = Get-Content -LiteralPath (Join-Path $PSScriptRoot "..\$relativePath") -Raw
        $version = $documentedVersions[$relativePath]
        if (-not $publicSurface.Contains("$releaseBase/download/v$version/Offhand-Companion-v$version.zip") -or
            $publicSurface -match 'releases/latest/download/Offhand-Companion\.zip') {
            throw "$relativePath must link the versioned Companion $version archive."
        }
    }
    $curseForgeDescription = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\docs\CURSEFORGE_DESCRIPTION.md') -Raw
    # The formatted listing links to the maintained download guide. The Markdown fallback links directly.
    $formattedListing = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\docs\CURSEFORGE_DESCRIPTION.html') -Raw
    if (-not $formattedListing.Contains('https://apps.microsoft.com/detail/9PL4PW84Q90W') -or
        -not $formattedListing.Contains('https://www.offhandwow.com/companion.html#install')) {
        throw 'The formatted listing must link to the Store and the Companion download guide.'
    }
    $listingPortable = $publicPortable
    if (-not $curseForgeDescription.Contains('https://apps.microsoft.com/detail/9PL4PW84Q90W') -or
        -not $curseForgeDescription.Contains("$releaseBase/tag/v$listingPortable") -or
        $curseForgeDescription -match 'releases/latest/download/Offhand-Companion\.zip') {
        throw 'The CurseForge description must recommend the Store and identify the published portable Companion.'
    }
    $addonInit = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Core\Init.lua') -Raw
    if ($addonInit -notmatch 'companionArchiveName = Offhand\.companionFullVersion == "2\.1\.2-beta\.20"' -or
        $addonInit -notmatch '"Offhand-Companion-v" \.\. Offhand\.companionFullVersion \.\. "\.zip"' -or
        $addonInit -notmatch 'Offhand\.companionStoreUrl = "https://apps\.microsoft\.com/detail/9PL4PW84Q90W"' -or
        $addonInit -notmatch 'Offhand\.companionPortableDownloadUrl = "https://github\.com/N4UX-GIT/Offhand-DualMonitor/releases/download/v"' -or
        $addonInit -notmatch 'Offhand\.companionDownloadUrl = Offhand\.companionStoreUrl') {
        throw 'The addon must recommend Microsoft Store while preserving the pinned Beta 20 and versioned future portable URLs.'
    }
    $addonOptions = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\UI\Options.lua') -Raw
    $englishLocale = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Locales\enUS.lua') -Raw
    if ($addonOptions -notmatch 'local COMPANION_DOWNLOAD_URL = Offhand\.companionDownloadUrl' -or
        $addonOptions -notmatch 'text = L\["COMPANION_DOWNLOAD_LINK_TEXT"\]' -or
        $englishLocale -notmatch 'Recommended for Windows: copy the Microsoft Store address below' -or
        $englishLocale -notmatch 'offhandwow\.com/companion\.html') {
        throw 'The addon options must recommend the Microsoft Store Companion URL.'
    }
    $linuxGuide = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Companion\Linux.md') -Raw
    if ($linuxGuide -notmatch 'Wine/Proton runner must also match' -or
        $linuxGuide -notmatch 'Pre-launch script' -or
        $linuxGuide -notmatch 'WINEPREFIX') {
        throw 'Linux guide must document the matching prefix, matching runner, and Lutris pre-launch setup.'
    }
    Write-Output 'PASS: portable update checks remain user initiated; Store availability checks have separate coverage'
    Write-Output 'PASS: update checks follow the Microsoft Store or portable GitHub distribution channel'
    Write-Output 'PASS: polling is restricted to known WoW process names and topology handoff failures block unsafe spans'
    Write-Output 'PASS: manual restore returns focus and border failures include actionable diagnostics'
    Write-Output 'PASS: render resize handshake stays within ordinary window geometry and restores exact bounds'
    Write-Output 'PASS: manual restore uses remembered bounds while missing-display recovery fills Mainhand'
    Write-Output 'PASS: Companion avoids startup persistence and process-token inspection'
    Write-Output 'PASS: single-instance guard prevents duplicate Companion tray processes'
    Write-Output 'PASS: DPI-scaled dashboard geometry keeps wrapped status and configuration controls separate'
    Write-Output 'PASS: detailed addon verification remains available in the activity log'
    Write-Output 'PASS: hotkeyless display identification and multi-monitor selection remain separated at enlarged DPI'
    Write-Output 'PASS: Linux compatibility documentation is included by the release packager'
    Write-Output 'PASS: addon-only releases attach the frozen Beta 20 Companion assets by exact hash'
    Write-Output "PASS: prepared release docs pin Companion $preparedVersion and the live website points to $publicPortable"
    Write-Output 'PASS: release ZIPs are portable and Linux guidance covers prefix/runner matching'
    Write-Output 'PASS: all shipped Companion executables use the consistent Offhand.exe name'
    Write-Output 'PASS: release packaging preserves and verifies one canonical Companion executable'
} finally {
    if (Test-Path -LiteralPath $testExe) { Remove-Item -LiteralPath $testExe }
    if (Test-Path -LiteralPath $layoutTestExe) { Remove-Item -LiteralPath $layoutTestExe }
}
