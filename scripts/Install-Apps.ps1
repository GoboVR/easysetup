<#
 EasySetup Phase 2: install apps from config\apps.json with winget (silent). 'manual' entries are only listed. Safe to re-run (already-installed apps are skipped).
 Usage: Install-Apps.ps1 [-Config <apps.json>] [-Only <name,name>] [-DryRun] [-NoReboot] [-RebootTimeoutMin 30]
 At the end a small Yes/No window asks to restart (drivers like VB-Cable and VMware need it); no answer for -RebootTimeoutMin = yes. No question on -DryRun, -NoReboot, or if any install FAILED.      (needs admin)
 winget is not part of LTSC; if it is missing this runs Install-Winget.ps1 first.
#>
param([string]$Config = (Join-Path $PSScriptRoot '..\config\apps.json'), [string]$Offline = (Join-Path $PSScriptRoot '..\offline'), [string[]]$Only, [switch]$DryRun, [switch]$NoReboot, [int]$RebootTimeoutMin = 30)
$ErrorActionPreference = 'Continue'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
$w = (Get-Command winget -ErrorAction SilentlyContinue).Source
if (-not $w) { $w = (Get-ChildItem 'C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller*\winget.exe' -ErrorAction SilentlyContinue | Select-Object -Last 1).FullName }
if (-not $w -and -not $DryRun) { & (Join-Path $PSScriptRoot 'Install-Winget.ps1'); $w = (Get-ChildItem 'C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller*\winget.exe' -ErrorAction SilentlyContinue | Select-Object -Last 1).FullName }
if (-not $w -and -not $DryRun) { throw 'winget not found.' }
$apps = (Get-Content $Config -Raw | ConvertFrom-Json).apps
$res = @(); $todo = @()
foreach ($a in $apps) {
    if ($Only -and ($Only -notcontains $a.name)) { continue }
    if ($a.installer) {
        $i = $a.installer; $file = $null
        if ($i.offlineFile -and (Test-Path $Offline)) { $file = Get-ChildItem $Offline -Filter $i.offlineFile -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }
        if (-not $file -and $i.url) { $file = Join-Path $env:TEMP (Split-Path $i.url -Leaf); if (-not $DryRun) { Log "downloading $($a.name)"; try { Invoke-WebRequest $i.url -OutFile $file -UseBasicParsing } catch { $file = $null } } }
        if (-not $file) { $todo += "$($a.name): installer not found (put it in $Offline) - $($a.note)"; continue }
        if ($DryRun) { Log "would run silent installer for $($a.name): $file $($i.silentArgs)"; continue }
        if ($file -like '*.zip') { $d = Join-Path $env:TEMP ("es-" + $a.name -replace '\W'); Expand-Archive $file $d -Force; $file = Get-ChildItem $d -Recurse -Filter $i.zipEntry | Select-Object -First 1 -ExpandProperty FullName }
        if (-not $file) { $todo += "$($a.name): installer not found inside the zip"; continue }
        Log "installing $($a.name) (silent)"
        $p = Start-Process $file -ArgumentList $i.silentArgs -Wait -PassThru
        $ok = $p.ExitCode -in 0, 3010, 1641
        if (-not $i.verified) { Log "  note: silent switch for $($a.name) is not verified yet; exit code $($p.ExitCode)" }
        $res += [pscustomobject]@{ App = $a.name; Result = $(if ($ok) { 'OK' } else { "FAILED ($($p.ExitCode))" }) }
        continue
    }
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
$anyFail = $res | Where-Object { $_.Result -like 'FAILED*' }
if (-not $DryRun -and -not $NoReboot -and -not $anyFail -and $res) {
    & (Join-Path $PSScriptRoot '..\bootstrap\Ask-Reboot.ps1') -TimeoutMin $RebootTimeoutMin -Title 'EasySetup apps are installed.'
}
