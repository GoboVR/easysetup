<#
 EasySetup DriverBackup. Run on the STOCK Windows (e.g. the Acer before wiping) to save everything needed to reinstall it.
 Backup:   DriverBackup.ps1 [-Out <folder>] [-WifiProfiles]
 Restore:  DriverBackup.ps1 -Restore <backup folder>
 Output (default: DriverBackup-<PC>-<date> next to this script, so run it from a USB stick / the SD card):
   drivers\      every third-party driver package (pnputil /export-driver, DISM fallback)
   devices.csv   all devices + driver versions       systeminfo.txt   hardware/OS summary
   apps.txt      installed programs                    oem-key.txt      firmware-embedded Windows key (if any)
   wifi\         Wi-Fi profiles (ONLY with -WifiProfiles; they contain the passwords in clear text)
 Read-only on the system: it only copies things out. Nothing is uninstalled or changed.
#>
param([string]$Out, [string]$Restore, [switch]$WifiProfiles)
$ErrorActionPreference = 'Continue'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Log 'Needs admin. Relaunching elevated...'
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', "`"$PSCommandPath`"")
    if ($Out) { $a += @('-Out', "`"$Out`"") }
    if ($Restore) { $a += @('-Restore', "`"$Restore`"") }
    if ($WifiProfiles) { $a += '-WifiProfiles' }
    if (-not $Out -and -not $Restore) { $a += @('-Out', "`"$(Join-Path $PSScriptRoot ('DriverBackup-{0}-{1}' -f $env:COMPUTERNAME, (Get-Date -Format yyyyMMdd)))`"") }
    Start-Process powershell.exe -ArgumentList $a -Verb RunAs
    return
}

if ($Restore) {
    $d = Join-Path $Restore 'drivers'
    if (-not (Test-Path $d)) { throw "No drivers folder in $Restore" }
    Log "Installing drivers from $d (this can take several minutes)"
    pnputil.exe /add-driver "$d\*.inf" /subdirs /install
    Log 'Done. Check Device Manager for anything still marked with a yellow warning; reboot if asked.'
    return
}

if (-not $Out) { $Out = Join-Path $PSScriptRoot ('DriverBackup-{0}-{1}' -f $env:COMPUTERNAME, (Get-Date -Format yyyyMMdd)) }
New-Item -ItemType Directory -Force -Path $Out, "$Out\drivers" | Out-Null
Start-Transcript -Path "$Out\backup.log" -Force | Out-Null
Log "Saving to $Out"

Log 'systeminfo'
systeminfo.exe | Out-File "$Out\systeminfo.txt" -Encoding utf8
try { Get-CimInstance Win32_BIOS | Format-List Manufacturer, SMBIOSBIOSVersion, ReleaseDate, SerialNumber | Out-File "$Out\systeminfo.txt" -Append -Encoding utf8 } catch {}
try { Get-CimInstance Win32_BaseBoard | Format-List Manufacturer, Product, Version | Out-File "$Out\systeminfo.txt" -Append -Encoding utf8 } catch {}

Log 'device list'
try {
    Get-CimInstance Win32_PnPSignedDriver | Where-Object DeviceName |
        Select-Object DeviceName, DeviceClass, Manufacturer, DriverProviderName, DriverVersion, DriverDate, InfName, HardWareID |
        Sort-Object DeviceClass, DeviceName | Export-Csv "$Out\devices.csv" -NoTypeInformation -Encoding utf8
    Get-PnpDevice -PresentOnly | Where-Object { $_.Status -ne 'OK' } |
        Select-Object Class, FriendlyName, Status, InstanceId | Export-Csv "$Out\devices-with-problems.csv" -NoTypeInformation -Encoding utf8
} catch { Log "device list failed: $_" }

Log 'installed programs'
$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object DisplayName |
    Sort-Object DisplayName -Unique | ForEach-Object { '{0}  {1}  ({2})' -f $_.DisplayName, $_.DisplayVersion, $_.Publisher } |
    Out-File "$Out\apps.txt" -Encoding utf8
try { Get-AppxPackage -AllUsers | Select-Object -ExpandProperty Name | Sort-Object | Out-File "$Out\apps-store.txt" -Encoding utf8 } catch {}

Log 'Windows key embedded in firmware'
try {
    $k = (Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKey
    if ($k) { "OEM key: $k" | Out-File "$Out\oem-key.txt" -Encoding utf8; Log 'found an OEM key (saved to oem-key.txt, keep that file private)' }
    else { 'No key in firmware.' | Out-File "$Out\oem-key.txt" -Encoding utf8; Log 'no firmware key' }
} catch { Log "key lookup failed: $_" }

if ($WifiProfiles) {
    Log 'Wi-Fi profiles (with passwords in clear text, keep private)'
    New-Item -ItemType Directory -Force -Path "$Out\wifi" | Out-Null
    netsh.exe wlan export profile key=clear folder="$Out\wifi" | Out-Null
}

Log 'exporting drivers with pnputil (can take several minutes)'
pnputil.exe /export-driver * "$Out\drivers" | Out-File "$Out\pnputil-export.txt" -Encoding utf8
$n = @(Get-ChildItem "$Out\drivers" -Filter *.inf -Recurse -ErrorAction SilentlyContinue).Count
if ($n -eq 0) {
    Log 'pnputil exported nothing, trying DISM'
    try { Export-WindowsDriver -Online -Destination "$Out\drivers" | Out-Null } catch { Log "DISM failed: $_" }
    $n = @(Get-ChildItem "$Out\drivers" -Filter *.inf -Recurse -ErrorAction SilentlyContinue).Count
}
$mb = [math]::Round((Get-ChildItem $Out -Recurse -File | Measure-Object Length -Sum).Sum / 1MB)
Log ("DONE: {0} driver packages, {1} MB total in {2}" -f $n, $mb, $Out)
if ($n -eq 0) { Log 'WARNING: no drivers were exported. Do NOT wipe the PC yet.' }
Log 'Restore later with:  DriverBackup.ps1 -Restore "<this folder>"'
Stop-Transcript | Out-Null
