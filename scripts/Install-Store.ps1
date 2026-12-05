<#
 EasySetup Phase 2 (OPTIONAL, off by default): add the Microsoft Store to LTSC, which does not ship it. Unsupported by Microsoft; a Windows update may break it.
 Method: `wsreset.exe -i` downloads and installs the Store + dependencies from Microsoft (needs internet). Idempotent.
 Signing in to the Store is manual. Usage: Install-Store.ps1 [-TimeoutMin 20]      (needs admin)
#>
param([int]$TimeoutMin = 20)
$ErrorActionPreference = 'Stop'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
function Has-Store { [bool](Get-AppxPackage -AllUsers -Name Microsoft.WindowsStore -ErrorAction SilentlyContinue) }
if (Has-Store) { Log 'Microsoft Store already installed.'; return }
Log 'wsreset -i (installing the Store, a few minutes)'
Start-Process wsreset.exe -ArgumentList '-i' -WindowStyle Hidden
$end = (Get-Date).AddMinutes($TimeoutMin)
while ((Get-Date) -lt $end -and -not (Has-Store)) { Start-Sleep 15 }
if (Has-Store) {
    Log ('DONE: ' + (Get-AppxPackage -AllUsers -Name Microsoft.WindowsStore | Select-Object -First 1 -ExpandProperty PackageFullName) + '. Sign out and back in if it is not in Start yet.')
} else { Log "FAILED: Store not installed after $TimeoutMin min. Check internet; try again after a reboot."; exit 1 }
