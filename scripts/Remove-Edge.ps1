<#
 EasySetup Phase 2: remove Microsoft Edge (the browser only; WebView2 is kept because other apps need it).
 Method taken from the open-source WinUtil tweak "Microsoft Edge - Remove" (ChrisTitusTech/winutil, config/tweaks.json, WPFTweaksRemoveEdge):
 Edge's own uninstaller refuses to run on non-EEA Windows, but unlocks if a dummy MicrosoftEdge.exe exists in the legacy SystemApps folder.
 Safety: run it LAST. By default it refuses unless a replacement browser (Waterfox) is installed, Tailscale is signed in and Steam
 has a saved login, because Edge is the browser used for those logins. Use -SkipChecks only for tests.
 Usage:  Remove-Edge.ps1 [-DryRun] [-SkipChecks] [-NoReinstallBlock]      (needs admin)
#>
param([switch]$DryRun, [switch]$SkipChecks, [switch]$NoReinstallBlock)
$ErrorActionPreference = 'Stop'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }

$app = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
$setup = $null
if (Test-Path -LiteralPath $app) { $setup = Get-ChildItem -Path (Join-Path $app '*\Installer\setup.exe') -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1 }
if (-not $setup) { Log 'Edge is not installed (no Installer\setup.exe). Nothing to do.'; return }

if (-not $SkipChecks) {
    $problems = @()
    $wf = @("$env:ProgramFiles\Waterfox\waterfox.exe", "${env:ProgramFiles(x86)}\Waterfox\waterfox.exe", "$env:LOCALAPPDATA\Waterfox\waterfox.exe") | Where-Object { Test-Path $_ }
    if (-not $wf) { $problems += 'Waterfox is not installed' }
    $ts = "$env:ProgramFiles\Tailscale\tailscale.exe"
    if (-not (Test-Path $ts)) { $problems += 'Tailscale is not installed' }
    else { $st = & $ts status 2>&1 | Out-String; if ($st -match 'Logged out|NeedsLogin|stopped|not logged') { $problems += 'Tailscale is not signed in' } }
    $vdf = "${env:ProgramFiles(x86)}\Steam\config\loginusers.vdf"
    if (-not ((Test-Path $vdf) -and ((Get-Content $vdf -Raw) -match '"AccountName"'))) { $problems += 'Steam has no saved login' }
    if ($problems) {
        Log ('Edge would NOT be removed yet: ' + ($problems -join '; ') + '. Fix those first (or use -SkipChecks for a test).')
        if ($DryRun) { return } else { exit 2 }
    }
}

Log "Edge installer: $($setup.FullName)  (version folder $($setup.Directory.Parent.Name))"
if ($DryRun) { Log 'DRY RUN: would create the dummy MicrosoftEdge.exe, run the uninstaller, delete the dummy, and set the reinstall block.'; return }

try { Checkpoint-Computer -Description 'EasySetup: before Edge removal' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; Log 'restore point created' } catch { Log "restore point skipped: $($_.Exception.Message)" }
Get-Process msedge -ErrorAction SilentlyContinue | Stop-Process -Force

$dummy = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe\MicrosoftEdge.exe"
New-Item -Path $dummy -Force | Out-Null
try { $p = Start-Process -FilePath $setup.FullName -ArgumentList '--uninstall --system-level --force-uninstall --delete-profile' -Wait -PassThru; Log "uninstaller exit code $($p.ExitCode) (19 is normal here; success is judged by the files below)" }
finally { Remove-Item -LiteralPath $dummy -Force -ErrorAction SilentlyContinue; Remove-Item -LiteralPath (Split-Path $dummy) -Force -ErrorAction SilentlyContinue }

if (-not $NoReinstallBlock) {
    # stops Windows Update from delivering Edge again (documented EdgeUpdate policy)
    $k = 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate'; New-Item -Path $k -Force | Out-Null
    New-ItemProperty -Path $k -Name DoNotUpdateToEdgeWithChromium -Value 1 -PropertyType DWord -Force | Out-Null
    Log 'reinstall block set (EdgeUpdate\DoNotUpdateToEdgeWithChromium=1)'
}
$left = Test-Path "$app\msedge.exe"; $left2 = @(Get-ChildItem "$app\*\msedge.dll" -ErrorAction SilentlyContinue).Count
if ($left -or $left2) { Log 'WARNING: Edge files are still present.'; exit 1 }
$wv = Test-Path "${env:ProgramFiles(x86)}\Microsoft\EdgeWebView\Application"
Log ("DONE: Edge removed. WebView2 runtime kept: $wv. To bring Edge back: winget install Microsoft.Edge")
