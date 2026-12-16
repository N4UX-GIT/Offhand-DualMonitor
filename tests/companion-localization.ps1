$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$temp = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('Offhand-locales-' + [guid]::NewGuid()))
$exe = Join-Path $temp.FullName 'LocalizationTest.exe'
Push-Location (Join-Path $PSScriptRoot '..\Companion')
try {
    & $compiler /nologo /target:exe /define:UI_PREVIEW /main:Offhand.Companion.LocalizationTest "/out:$exe" '@Locales\resources.rsp' /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll /r:System.Windows.Forms.dll Source\Program.cs Source\LayoutDocument.cs Source\WorkspaceLayoutService.cs Source\FlexibleWorkspaceEditor.cs ..\tests\CompanionLocalization.cs
    if ($LASTEXITCODE -ne 0) { throw 'Companion localization test compilation failed' }
    & $exe
    if ($LASTEXITCODE -ne 0) { throw 'Companion localization test failed' }
} finally {
    Pop-Location
    Remove-Item -LiteralPath $exe, (Join-Path $temp.FullName 'DashboardPreviewConfig.ini') -Force -ErrorAction SilentlyContinue
    [IO.Directory]::Delete($temp.FullName)
}
