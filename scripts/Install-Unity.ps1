<#
 EasySetup Phase 2: install Unity Editor(s) from config\unity.json with the standalone Unity CLI (Unity Hub 4.x no longer has headless install; it points to this CLI).
 Unity Hub itself comes from apps.json (winget Unity.UnityHub, an MSIX app). The CLI (unity.exe, from unity.com/install.ps1) is installed here if missing,
 with its AI-agent "skills" step turned off (UNITY_CLI_SKIP_SETUP=1). Verified with CLI 1.3.0 on 2026-12-04 (dry run only; the 7+ GB real install is not tested end to end).
 No Unity sign-in is needed to install; you activate the Personal license in the Hub afterwards.
 Usage: Install-Unity.ps1 [-Config <unity.json>] [-DryRun]      (run as the user who will use Unity; elevation is not required)
#>
param([string]$Config = (Join-Path $PSScriptRoot '..\config\unity.json'), [switch]$DryRun)
$ErrorActionPreference = 'Stop'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
$u = Join-Path $env:LOCALAPPDATA 'Unity\bin\unity.exe'
if (-not (Test-Path $u)) {
    Log 'installing the Unity CLI (downloads unity.exe from Unity''s CDN and checks its SHA-256)'
    if ($DryRun) { Log '  would run unity.com/install.ps1'; $u = 'unity' }
    else {
        $env:UNITY_CLI_SKIP_SETUP = '1'
        $f = Join-Path $env:TEMP 'unity-cli-install.ps1'
        Invoke-WebRequest https://unity.com/install.ps1 -OutFile $f -UseBasicParsing
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $f
        if (-not (Test-Path $u)) { throw 'Unity CLI install failed.' }
    }
}
$cfg = Get-Content $Config -Raw | ConvertFrom-Json
function U { param([string[]]$a) $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'; try { & $u @a 2>&1 | ForEach-Object { "$_" } } finally { $ErrorActionPreference = $old } }
if ($cfg.installPath -and -not $DryRun) { Log "install path: $($cfg.installPath)"; New-Item -ItemType Directory -Force $cfg.installPath | Out-Null; U @('install-path', '-s', $cfg.installPath) | Out-Null }
$have = if ($DryRun -and $u -eq 'unity') { '' } else { (U @('editors', '-i')) -join "`n" }
foreach ($e in $cfg.editors) {
    if ($have -match [regex]::Escape($e.version)) { Log "Unity $($e.version) already installed"; continue }
    $a = @('install', $e.version, '--changeset', $e.changeset, '--accept-eula', '--yes', '--no-elevate')
    foreach ($m in $e.modules) { $a += @('--module', $m) }
    if ($e.modules) { $a += '--child-modules' }
    if ($DryRun) { $a += '--dry-run' }
    Log "installing Unity $($e.version) with $($e.modules -join ', ') (large download)"
    U $a | ForEach-Object { Log "  $_" }
}
if (-not $DryRun) { Log 'installed editors:'; U @('editors', '-i') | ForEach-Object { Log "  $_" } }
