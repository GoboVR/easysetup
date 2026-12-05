<#
 EasySetup Phase 2: install Unity Editor(s) from config\unity.json with Unity Hub's headless CLI. Unity Hub itself comes from apps.json (winget Unity.UnityHub).
 No Unity sign-in is needed to install; the editor license (Personal) is activated by you in the Hub afterwards.
 Usage: Install-Unity.ps1 [-Config <unity.json>] [-DryRun]      (needs admin)
#>
param([string]$Config = (Join-Path $PSScriptRoot '..\config\unity.json'), [switch]$DryRun)
$ErrorActionPreference = 'Stop'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
$hub = @("$env:ProgramFiles\Unity Hub\Unity Hub.exe", "${env:ProgramFiles(x86)}\Unity Hub\Unity Hub.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $hub) { throw 'Unity Hub is not installed (winget install -e --id Unity.UnityHub).' }
$cfg = Get-Content $Config -Raw | ConvertFrom-Json
function Hub { param([string[]]$a) & $hub -- --headless @a 2>&1 | ForEach-Object { "$_" } }
if ($cfg.installPath) { Log "install path: $($cfg.installPath)"; if (-not $DryRun) { New-Item -ItemType Directory -Force $cfg.installPath | Out-Null; Hub @('install-path', '-s', $cfg.installPath) | Out-Null } }
$have = (Hub @('editors', '-i')) -join "`n"
foreach ($e in $cfg.editors) {
    if ($have -match [regex]::Escape($e.version)) { Log "Unity $($e.version) already installed"; continue }
    $a = @('install', '--version', $e.version, '--changeset', $e.changeset)
    foreach ($m in $e.modules) { $a += @('--module', $m) }
    if ($e.modules) { $a += '--childModules' }
    Log "installing Unity $($e.version) with $($e.modules -join ', ') (large download)"
    if ($DryRun) { Log "  would run: Unity Hub -- --headless $($a -join ' ')"; continue }
    Hub $a | ForEach-Object { Log "  $_" }
}
if (-not $DryRun) { Log 'installed editors:'; Hub @('editors', '-i') | ForEach-Object { Log "  $_" } }
