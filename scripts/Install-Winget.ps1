<#
 EasySetup Phase 2: install winget (App Installer) on LTSC, which does not ship it. Idempotent.
 Uses Microsoft's official release (github.com/microsoft/winget-cli) and Add-AppxProvisionedPackage (works from an SSH session; Add-AppxPackage does not: access denied).
 Tested on a clean LTSC VM 2026-12-04: PROVISION-OK, winget 1.29.380. Retries because Windows servicing (TiWorker) busy right after install made it fail once.
 Afterwards call winget by its full path or open a new sign-in; the current session's PATH does not see it yet.
 Usage: Install-Winget.ps1      (needs admin)
#>
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12,Tls13'
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m) }
function Find-Winget { Get-ChildItem 'C:\Program Files\WindowsApps\Microsoft.DesktopAppInstaller*\winget.exe' -ErrorAction SilentlyContinue | Select-Object -Last 1 -ExpandProperty FullName }
if ($w = Find-Winget) { Log "winget already present: $w"; return }
$d = Join-Path $env:ProgramData 'EasySetup\winget'; New-Item -ItemType Directory -Force $d | Out-Null; Set-Location $d
$rel = Invoke-RestMethod https://api.github.com/repos/microsoft/winget-cli/releases/latest
foreach ($pat in '*.msixbundle', '*Dependencies.zip', '*License1.xml') {
    $a = $rel.assets | Where-Object name -like $pat | Select-Object -First 1; Log "downloading $($a.name)"; Invoke-WebRequest $a.browser_download_url -OutFile $a.name
}
# the bundle is signed by Microsoft; refuse anything else
$sig = Get-AuthenticodeSignature (Get-Item *.msixbundle).FullName
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft') { throw "bad signature on the msixbundle: $($sig.Status) $($sig.SignerCertificate.Subject)" }
Expand-Archive -Force DesktopAppInstaller_Dependencies.zip deps
$deps = Get-ChildItem deps\x64\*.appx | ForEach-Object FullName
for ($try = 1; $try -le 4; $try++) {
    try {
        Add-AppxProvisionedPackage -Online -PackagePath (Get-Item *.msixbundle).FullName -DependencyPackagePath $deps -LicensePath (Get-Item *License1.xml).FullName | Out-Null
        Log 'provisioned'; break
    } catch { Log "attempt $try failed: $($_.Exception.Message)"; if ($try -eq 4) { throw }; Start-Sleep 60 }
}
Start-Sleep 15
if ($w = Find-Winget) { Log "DONE: $w ($(& $w --version))" } else { throw 'provisioned but winget.exe not found' }
