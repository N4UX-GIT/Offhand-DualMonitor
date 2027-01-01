param([string]$SourceDirectory = (Join-Path $PSScriptRoot '../Companion/Source'), [string]$OutputPath)
$ErrorActionPreference='Stop'
$allowed=@(
 # System commit headroom at span time. Takes no process handle.
 'psapi.dll!GetPerformanceInfo',
 # Overlapped read notification on the CoA addon's own static TOC marker.
 'kernel32.dll!CreateFileW','kernel32.dll!DeviceIoControl','kernel32.dll!CancelIoEx','kernel32.dll!GetOverlappedResult',
 'uxtheme.dll!SetWindowTheme',
 # Read the Windows client-area animation preference for the update button.
 'user32.dll!SystemParametersInfoW',
 'user32.dll!GetSystemMetricsForDpi','user32.dll!GetDpiForWindow',
 'kernel32.dll!GetCurrentPackageFullName','kernel32.dll!GetCurrentPackageFamilyName',
 'kernel32.dll!MoveFileEx','user32.dll!GetDisplayConfigBufferSizes','user32.dll!QueryDisplayConfig',
 'user32.dll!GetSourceName','user32.dll!GetTargetName','user32.dll!GetColorInfo','user32.dll!MonitorFromRect','user32.dll!GetMonitorInfo',
 'shcore.dll!GetScaleFactorForMonitor','user32.dll!GetWindowPlacement','user32.dll!SetWindowPlacement',
 'user32.dll!EnumWindows','user32.dll!GetWindowThreadProcessId','user32.dll!GetClassName','user32.dll!IsWindowVisible','user32.dll!IsZoomed',
 'user32.dll!IsIconic','user32.dll!ShowWindow','user32.dll!SetForegroundWindow','user32.dll!GetWindowLong',
 # Read foreground ownership only to decide whether to show a Windows notification.
 'user32.dll!GetForegroundWindow',
 'user32.dll!SetWindowLong','kernel32.dll!SetLastError','kernel32.dll!OpenProcess',
 'kernel32.dll!QueryFullProcessImageName','kernel32.dll!GetProcessTimes','kernel32.dll!WaitForSingleObject','user32.dll!SetWindowPos',
 'user32.dll!SetWindowRgn','user32.dll!GetWindowRgn','user32.dll!GetClientRect','user32.dll!ClientToScreen','user32.dll!IsHungAppWindow',
 'gdi32.dll!GetRgnBox','gdi32.dll!CreateRectRgn','gdi32.dll!CombineRgn','gdi32.dll!DeleteObject',
 'user32.dll!GetWindowRect','user32.dll!GetSystemMetrics','user32.dll!EnumDisplayDevices',
 'user32.dll!SetThreadDpiAwarenessContext',
 'wtsapi32.dll!WTSQuerySessionInformationW','wtsapi32.dll!WTSFreeMemory',
 'wtsapi32.dll!WTSRegisterSessionNotification','wtsapi32.dll!WTSUnRegisterSessionNotification'
)
$pattern='\[DllImport\("(?<dll>[^"]+)"(?<args>[^\]]*)\)\]\s*(?:\[return:[^\]]+\]\s*)*(?:public|private|internal)\s+static\s+extern\s+\S+\s+(?<name>\w+)\s*\('
$denied='\b(ReadProcessMemory|WriteProcessMemory|VirtualAllocEx|CreateRemoteThread|NtReadVirtualMemory|NtWriteVirtualMemory|SetWindowsHookEx|SendInput|SendMessage|PostMessage|SendKeys|keybd_event|mouse_event|GetProcAddress|LoadLibrary|PROCESS_ALL_ACCESS|PROCESS_VM_READ|PROCESS_VM_WRITE)\b'
# Source/target names and color requests all read DisplayConfigGetDeviceInfo.
$aliases=@{GetSourceName='DisplayConfigGetDeviceInfo';GetTargetName='DisplayConfigGetDeviceInfo';GetColorInfo='DisplayConfigGetDeviceInfo';GetMonitorInfo='GetMonitorInfoW';MoveFileEx='MoveFileExW'}
$found=@();$files=@();$excluded=@();$allSource=''
foreach($file in Get-ChildItem -LiteralPath $SourceDirectory -Filter '*.cs' -File){
 $source=[IO.File]::ReadAllText($file.FullName);$allSource+=$source+"`n"
 if($source -match $denied){throw ('Restricted native/process/input symbol in '+$file.Name+': '+$matches[0])}
 if($source -cmatch '\.\s*(MainModule|Modules|SafeHandle)\b'){throw ('Restricted managed process accessor in '+$file.Name+': '+$matches[0])}
 # This existing experiment has a different build entry point and is not
 # compiled by the ordinary candidate builder. Never count it as shipped code.
 if($file.Name -eq 'SpanPresentationTest.cs'){$excluded+=$file.Name;continue}
 $imports=[regex]::Matches($source,$pattern)
 if($imports.Count -ne [regex]::Matches($source,'\[DllImport\(').Count){throw 'Unrecognized native import declaration requires review.'}
 foreach($import in $imports){
  $key=$import.Groups['dll'].Value+'!'+$import.Groups['name'].Value
  if($allowed -cnotcontains $key){throw ('Unreviewed native import: '+$key)}
  $entry=[regex]::Match($import.Groups['args'].Value,'EntryPoint\s*=\s*"([^"]+)"')
  $expected=if($aliases.ContainsKey($import.Groups['name'].Value)){$aliases[$import.Groups['name'].Value]}else{$import.Groups['name'].Value}
  if($entry.Success -and $entry.Groups[1].Value -cne $expected){throw ('Unreviewed native entry point: '+$key)}
  $found+=$key
 }
 $files+=[ordered]@{path=$file.Name;sha256=(Get-FileHash -LiteralPath $file.FullName).Hash}
}
if(-not $files.Count){throw 'No Companion source found.'}
if ([regex]::Matches($allSource,'\bSystemParametersInfoW\b').Count -ne 2 -or
    $allSource -cnotmatch 'const uint SPI_GETCLIENTAREAANIMATION = 0x1042;' -or
    $allSource -cnotmatch 'SystemParametersInfoW\(SPI_GETCLIENTAREAANIMATION, 0, out motion, 0\)'){
 throw 'Animation preference query changed and requires review.'
}
$calls=[regex]::Matches($allSource,'NativeMethods\.OpenProcess\(').Count
$allProcessReferences=[regex]::Matches($allSource,'\bOpenProcess\s*\(').Count
$limited=[regex]::Matches($allSource,'NativeMethods\.OpenProcess\(\s*NativeMethods\.PROCESS_QUERY_LIMITED_INFORMATION\s*,\s*false\s*,\s*process\.Id\s*\)').Count
$lifetime=[regex]::Matches($allSource,'NativeMethods\.OpenProcess\(\s*NativeMethods\.PROCESS_QUERY_LIMITED_INFORMATION\s*\|\s*NativeMethods\.SYNCHRONIZE\s*,\s*false\s*,\s*client\.Pid\s*\)').Count
if($calls -ne 2 -or $limited -ne 1 -or $lifetime -ne 1 -or $allProcessReferences -ne 3){throw 'Process access changed and requires review.'}
foreach($constant in @{PROCESS_QUERY_LIMITED_INFORMATION='0x1000';SYNCHRONIZE='0x00100000'}.GetEnumerator()){
 if([regex]::Matches($allSource,"const\s+uint\s+$($constant.Key)\s*=\s*$($constant.Value)\s*;").Count -ne 1){
  throw ('Process access constant changed: '+$constant.Key)
 }
}
# Keep the watcher on the explicit Win32 access path. Process.Handle opens
# broader access inside the framework, outside the import list above.
$selection=[regex]::Match($allSource,'(?ms)^    internal sealed class WoWClientSelection\b.*?^    \}')
$relaunch=[regex]::Match($allSource,'(?ms)^    internal static class RelaunchProcess\b.*?^    \}')
if(!$selection.Success -or !$relaunch.Success -or
   ($selection.Value -cmatch '\b(Process|OpenLiveClient)\b') -or
   ($relaunch.Value -cmatch '(?<!\bclient)\.\s*Handle\b')){
 throw 'Managed process handle in the restart watcher requires review.'
}
if($found.Count -ne $allowed.Count -or @($found|Select-Object -Unique).Count -ne $allowed.Count){throw 'Native import surface changed and requires review.'}
$receipt=[ordered]@{kind='bounded-source-interaction-audit';files=$files;excludedExperimentalSources=$excluded;nativeImports=$found.Count;
 processPathQuery='PROCESS_QUERY_LIMITED_INFORMATION, executable path only';
 processLifetimeQuery='PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE, process identity and exit polling';
 limitations='Textual source tripwire, not a full security audit, runtime policy approval, Warden result or antivirus verdict.'}
if($OutputPath){$receipt|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $OutputPath -Encoding UTF8}
Write-Output ('PASS: '+$files.Count+' source files; '+$found.Count+' reviewed native declarations; restricted process/input symbols absent.')
