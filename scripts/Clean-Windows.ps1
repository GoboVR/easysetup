<#
 EasySetup Phase 2: cleanup, based on WinUtil's "Temporary Files - Remove" and "Disk Cleanup - Run" (ChrisTitusTech/winutil config/tweaks.json).
 DEFAULT (seconds): clears the TEMP folders (user + C:\Windows\Temp) and the Windows Update download cache. Files in use are skipped.
 -Full (SLOW, 10+ minutes; cleanmgr /VERYLOWDISK + DISM component cleanup): old update files and the component store. DISM /ResetBase also removes the
 ability to uninstall already-installed updates; add -SkipResetBase to keep it. Only worth it on an old install; on a fresh one there is little to gain.
 Usage:  Clean-Windows.ps1 [-DryRun] [-Full] [-SkipResetBase]      (needs admin)
#>
param([switch]$DryRun, [switch]$Full, [switch]$SkipResetBase)
$ErrorActionPreference = 'Continue'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
$free = { [math]::Round((Get-PSDrive C).Free / 1MB) }
$before = & $free
$sz = { param($p) [math]::Round((Get-ChildItem $p -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1MB) }
Log ("temp folders: user {0} MB, windows {1} MB" -f (& $sz $env:TEMP), (& $sz "$env:SystemRoot\Temp"))
if ($DryRun) { Log ('DRY RUN: would clear TEMP and the update download cache' + $(if ($Full) { ', then run cleanmgr and DISM' })); return }

Remove-Item -Path "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
Log 'temp folders cleared'
Stop-Service wuauserv -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
Start-Service wuauserv -ErrorAction SilentlyContinue
Log 'update download cache cleared'
if (-not $Full) { Log ('DONE (quick): freed about {0} MB. Use -Full for the slow deep clean.' -f ((& $free) - $before)); return }

if ($true) {
    Log 'cleanmgr /VERYLOWDISK (up to 10 min)'
    $p = Start-Process cleanmgr.exe -ArgumentList '/d C: /VERYLOWDISK' -PassThru
    if (-not $p.WaitForExit(600000)) { $p.Kill(); Log 'cleanmgr timed out and was stopped' }
}
$args = '/online /Cleanup-Image /StartComponentCleanup' + $(if (-not $SkipResetBase) { ' /ResetBase' })
Log "DISM $args"
Start-Process Dism.exe -ArgumentList $args -Wait -NoNewWindow
Log ("DONE: freed about {0} MB (free now {1} MB)" -f ((& $free) - $before), (& $free))
