<#
 EasySetup Phase 2: apply the picked Windows tweaks (config\tweaks.json "apply" list; decisions and reasons in docs\TWEAKS.md).
 Registry/service values are taken from the open-source WinUtil tweaks (ChrisTitusTech/winutil config/tweaks.json), reviewed 2026-12-04.
 Every change records the previous value in C:\ProgramData\EasySetup\logs\tweaks-undo-<time>.json so it can be reverted:  Apply-Tweaks.ps1 -Undo <that file>
 Usage:  Apply-Tweaks.ps1 [-Config <tweaks.json>] [-Only id,id] [-List] [-DryRun] [-SkipEdge] [-Undo <file>]      (needs admin; run as the user you want HKCU tweaks for)
 remove-edge always runs last and has its own safety checks (see Remove-Edge.ps1). remove-onedrive, hibernation-off and remove-edge are NOT covered by -Undo.
#>
param([string]$Config = (Join-Path $PSScriptRoot '..\config\tweaks.json'), [string[]]$Only, [switch]$List, [switch]$DryRun, [switch]$SkipEdge, [string]$Undo)
$ErrorActionPreference = 'Stop'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
$logDir = Join-Path $env:ProgramData 'EasySetup\logs'; New-Item -ItemType Directory -Force $logDir | Out-Null
$script:changes = [System.Collections.Generic.List[object]]::new()

function Set-Reg($path, $name, $value, $type = 'DWord') {
    $p = $path -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
    $old = $null; $had = $false
    if (Test-Path $p) { $item = Get-ItemProperty -Path $p -Name $name -ErrorAction SilentlyContinue; if ($null -ne $item -and $item.PSObject.Properties[$name]) { $had = $true; $old = $item.$name } }
    $script:changes.Add([pscustomobject]@{ kind = 'reg'; path = $p; name = $name; had = $had; old = $old; type = $type })
    if ($DryRun) { return }
    if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
    New-ItemProperty -Path $p -Name $name -Value $value -PropertyType $type -Force | Out-Null
}
function Set-Svc($name, $startup = 'Disabled') {
    $s = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $s) { Log "  service $name not present, skipped"; return }
    $old = (Get-CimInstance Win32_Service -Filter "Name='$name'").StartMode
    $script:changes.Add([pscustomobject]@{ kind = 'svc'; name = $name; old = $old })
    if ($DryRun) { return }
    Stop-Service $name -Force -ErrorAction SilentlyContinue
    Set-Service -Name $name -StartupType $startup
}
$ADV = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$POL = 'HKLM\SOFTWARE\Policies\Microsoft\Windows'

$tweaks = [ordered]@{
 'restore-point' = { Checkpoint-Computer -Description 'EasySetup: before tweaks' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop }
 'telemetry' = {
    Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' AllowTelemetry 0
    Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' Enabled 0
    Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy' TailoredExperiencesWithDiagnosticDataEnabled 0
    Set-Reg 'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' HasAccepted 0
    Set-Reg 'HKCU\Software\Microsoft\Input\TIPC' Enabled 0
    Set-Reg 'HKCU\Software\Microsoft\InputPersonalization' RestrictImplicitInkCollection 1
    Set-Reg 'HKCU\Software\Microsoft\InputPersonalization' RestrictImplicitTextCollection 1
    Set-Reg 'HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore' HarvestContacts 0
    Set-Reg 'HKCU\Software\Microsoft\Personalization\Settings' AcceptedPrivacyPolicy 0
    Set-Reg $ADV Start_TrackProgs 0
    Set-Reg 'HKCU\Software\Microsoft\Siuf\Rules' NumberOfSIUFInPeriod 0
    Set-Svc 'DiagTrack'; Set-Svc 'WerSvc'
    if (-not $DryRun) { try { Set-MpPreference -SubmitSamplesConsent 2 -ErrorAction Stop } catch { Log '  Defender sample submission not changed (Defender unavailable?)' } }
 }
 'activity-history' = { Set-Reg "$POL\System" EnableActivityFeed 1; Set-Reg "$POL\System" PublishUserActivities 0; Set-Reg "$POL\System" UploadUserActivities 0 }
 'location' = {
    Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' Value Deny String
    Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}' SensorPermissionState 0
    Set-Reg 'HKLM\SYSTEM\Maps' AutoUpdateEnabled 0
    Set-Svc 'lfsvc'
 }
 'consumer-features' = { Set-Reg "$POL\CloudContent" DisableWindowsConsumerFeatures 1 }
 'delivery-optimization' = { Set-Reg "$POL\DeliveryOptimization" DODownloadMode 0 }
 'wpbt' = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager' DisableWpbtExecution 1 }
 'device-companion-apps' = { Set-Reg "$POL\Device Metadata" PreventDeviceMetadataFromNetwork 1 }
 'explorer-auto-discovery' = {
    # WinUtil: flush the saved folder-type guesses so Explorer stops auto-detecting (slow folders)
    foreach ($k in 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags', 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\BagMRU') { if (-not $DryRun -and (Test-Path $k)) { Remove-Item $k -Recurse -Force } }
    Set-Reg 'HKCU\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' FolderType NotSpecified String
 }
 'end-task-right-click' = { Set-Reg "$ADV\TaskbarDeveloperSettings" TaskbarEndTask 1 }
 'windows-ai' = {
    # LTSC has no Copilot/Recall packages; these two policies are the cheap, safe part (not WinUtil's full package removal)
    Set-Reg "$POL\WindowsCopilot" TurnOffWindowsCopilot 1
    Set-Reg "$POL\WindowsAI" DisableAIDataAnalysis 1
 }
 'bing-start-search' = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' BingSearchEnabled 0 }
 'show-file-extensions' = { Set-Reg $ADV HideFileExt 0 }
 'show-hidden-files' = { Set-Reg $ADV Hidden 1 }
 'long-paths' = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' LongPathsEnabled 1 }
 'sticky-keys-off' = { Set-Reg 'HKCU\Control Panel\Accessibility\StickyKeys' Flags 506 String }
 'dark-theme' = { Set-Reg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' AppsUseLightTheme 0; Set-Reg 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize' SystemUsesLightTheme 0 }
 'teredo' = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' DisabledComponents 1; if (-not $DryRun) { & netsh.exe interface teredo set state disabled | Out-Null } }
 'ultimate-performance' = {
    if (-not $DryRun) {
        $plans = powercfg /list | Out-String
        if ($plans -notmatch 'Ultimate Performance') { powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null; $plans = powercfg /list | Out-String }
        if ($plans -match '([0-9a-f-]{36})\s+\(Ultimate Performance\)') { powercfg /setactive $Matches[1] } else { throw 'Ultimate Performance plan not available' }
    }
 }
 'hibernation-off' = { if (-not $DryRun) { powercfg.exe /hibernate off }; Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FlyoutMenuSettings' ShowHibernateOption 0 }
 'remove-onedrive' = {
    # simplified (WinUtil's own method is more elaborate): stop it, run its uninstaller, and set the sync-off policy
    Set-Reg "$POL\OneDrive" DisableFileSyncNGSC 1
    if (-not $DryRun) {
        Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
        foreach ($u in "$env:SystemRoot\SysWOW64\OneDriveSetup.exe", "$env:SystemRoot\System32\OneDriveSetup.exe") { if (Test-Path $u) { Start-Process $u -ArgumentList '/uninstall' -Wait } }
    }
 }
 'temp-files'   = { & (Join-Path $PSScriptRoot 'Clean-Windows.ps1') @(if ($DryRun) { '-DryRun' }) }
 'disk-cleanup' = { Log '  (the deep clean is Clean-Windows.ps1 -Full; skipped here because it takes 10+ minutes)' }
}

if ($Undo) {
    $items = Get-Content $Undo -Raw | ConvertFrom-Json
    foreach ($i in $items) {
        if ($i.kind -eq 'reg') {
            if ($i.had) { New-ItemProperty -Path $i.path -Name $i.name -Value $i.old -PropertyType $i.type -Force | Out-Null; Log "restored $($i.path)\$($i.name) = $($i.old)" }
            else { Remove-ItemProperty -Path $i.path -Name $i.name -ErrorAction SilentlyContinue; Log "removed $($i.path)\$($i.name)" }
        } elseif ($i.kind -eq 'svc') {
            $m = switch ($i.old) { 'Auto' { 'Automatic' } 'Manual' { 'Manual' } 'Disabled' { 'Disabled' } default { 'Manual' } }
            Set-Service -Name $i.name -StartupType $m; Log "service $($i.name) back to $m"
        }
    }
    Log 'undo done (services stay stopped until reboot; hibernation/OneDrive/Edge are not reverted)'; return
}

$ids = (Get-Content $Config -Raw | ConvertFrom-Json).apply
if ($List) { $ids; return }
if ($Only) { $ids = $ids | Where-Object { $Only -contains $_ } }
$res = @()
foreach ($id in ($ids | Where-Object { $_ -ne 'remove-edge' })) {
    if (-not $tweaks.Contains($id)) { $res += [pscustomobject]@{ Tweak = $id; Result = 'no implementation' }; continue }
    Log $id
    try { & $tweaks[$id]; $res += [pscustomobject]@{ Tweak = $id; Result = $(if ($DryRun) { 'dry-run' } else { 'OK' }) } }
    catch { Log "  FAILED: $($_.Exception.Message)"; $res += [pscustomobject]@{ Tweak = $id; Result = 'FAILED' } }
}
if (-not $DryRun -and $script:changes.Count) {
    $uf = Join-Path $logDir ("tweaks-undo-{0}.json" -f (Get-Date -Format yyyyMMdd-HHmmss))
    $script:changes | ConvertTo-Json -Depth 4 | Set-Content $uf -Encoding utf8; Log "undo file: $uf"
}
if (-not $SkipEdge -and ($ids -contains 'remove-edge') -and (-not $Only -or $Only -contains 'remove-edge')) {
    Log 'remove-edge (last; refuses unless Waterfox, Tailscale and Steam are set up)'
    & (Join-Path $PSScriptRoot 'Remove-Edge.ps1') @(if ($DryRun) { '-DryRun' })
    $res += [pscustomobject]@{ Tweak = 'remove-edge'; Result = $(if ($LASTEXITCODE -eq 0) { 'OK' } else { "exit $LASTEXITCODE" }) }
}
$res | Format-Table -AutoSize | Out-String | Write-Host
if (-not $DryRun) { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Log 'Explorer restarted so view settings apply; sign out/in or reboot for the rest.' }
