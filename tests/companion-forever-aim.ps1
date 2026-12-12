param([Parameter(Mandatory = $true)][string]$FixtureDirectory)
$ErrorActionPreference = 'Stop'
$fixture = [IO.Path]::GetFullPath($FixtureDirectory)
if (Test-Path -LiteralPath $fixture) { throw 'Choose a fresh directory for the synthetic client and bridge.' }
New-Item -ItemType Directory -Path $fixture | Out-Null
$root = Split-Path -Parent $PSScriptRoot
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$files = Get-ChildItem -LiteralPath (Join-Path $root 'Companion/Source') -Filter '*.cs'
$probe = Join-Path $fixture 'Probe.exe'
& $compiler /nologo /target:exe /main:Offhand.Companion.AimProbe "/out:$probe" /r:System.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll $files.FullName (Join-Path $PSScriptRoot 'CompanionForeverAimTrial.cs')
if ($LASTEXITCODE) { throw 'Aim trial compilation failed.' }
& $probe $fixture
if ($LASTEXITCODE) { throw 'Aim trial fixture failed.' }
& lua (Join-Path $PSScriptRoot 'support/forever-aim-topology.lua') (Join-Path $root 'Core/Viewport.lua') (Join-Path $fixture 'reported.lua')
if ($LASTEXITCODE) { throw 'Addon viewport fixture failed.' }
& lua (Join-Path $PSScriptRoot 'support/forever-aim-topology.lua') (Join-Path $root 'Core/Viewport.lua') (Join-Path $fixture 'local-original.lua') original
if ($LASTEXITCODE) { throw 'Original portrait viewport fixture failed.' }
& lua (Join-Path $PSScriptRoot 'support/forever-aim-topology.lua') (Join-Path $root 'Core/Viewport.lua') (Join-Path $fixture 'secondary-area.lua') secondary
if ($LASTEXITCODE) { throw 'Secondary area viewport fixture failed.' }
