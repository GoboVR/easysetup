<#
 EasySetup Phase 2: install apps from config\apps.json with winget (silent). 'manual' entries are only listed. Safe to re-run (already-installed apps are skipped).
 Usage: Install-Apps.ps1 [-Config <apps.json>] [-Only <name,name>] [-DryRun]      (needs admin)
 winget is not part of LTSC; it must already be installed (see docs/TEST-REPORT.md for how it got there in the test VM).
#>
param([string]$Config = (Join-Path $PSScriptRoot '..\config\apps.json'), [string[]]$Only, [switch]$DryRun)
$ErrorActionPreference = 'Continue'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
$w = (Get-Command winget -ErrorAction SilentlyContinue).Source
if (-not $w) { $w = (Get-ChildItem 'C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller*\winget.exe' -ErrorAction SilentlyContinue | Select-Object -Last 1).FullName }
if (-not $w) { throw 'winget not found.' }
$apps = (Get-Content $Config -Raw | ConvertFrom-Json).apps
$res = @(); $todo = @()
foreach ($a in $apps) {
    if ($Only -and ($Only -notcontains $a.name)) { continue }
    if ($a.manual) { $todo += "$($a.name): $($a.manual)"; continue }
    if (-not $a.winget) { $todo += "$($a.name): not automated yet ($($a.offline))"; continue }
    if ($DryRun) { Log "would install $($a.name) ($($a.winget))"; continue }
    Log "installing $($a.name)"
    & $w install -e --id $a.winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -Last 3 | ForEach-Object { Log "  $_" }
    $code = $LASTEXITCODE
    $ok = ($code -eq 0) -or ($code -eq -1978335189)   # -1978335189 = already installed / no upgrade
    $res += [pscustomobject]@{ App = $a.name; Result = $(if ($ok) { 'OK' } else { "FAILED ($code)" }) }
}
$res | Format-Table -AutoSize | Out-String | Write-Host
if ($todo) { Log 'TODO (manual):'; $todo | ForEach-Object { Log "  [ ] $_" } }
