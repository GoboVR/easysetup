<#
 EasySetup one-line starter. Downloads the bootstrap files for a PINNED git ref and runs them elevated.
 Usage (pin to a commit SHA, never run 'main' blindly):
   powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/GoboVR/easysetup/<SHA>/bootstrap/get.ps1))) -Ref <SHA>"
 Extra switches for bootstrap.ps1 can follow, e.g. -DryRun.
#>
param([Parameter(Mandatory)][string]$Ref, [switch]$DryRun, [switch]$NoRun)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
$ProgressPreference = 'SilentlyContinue'
$base = "https://raw.githubusercontent.com/GoboVR/easysetup/$Ref/bootstrap"
$dir = Join-Path $env:ProgramData 'EasySetup\bootstrap'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
foreach ($f in 'bootstrap.ps1', 'bootstrap.json', 'authorized_keys', 'bootstrap.bat') {
    Write-Host "downloading $f ($Ref)"
    Invoke-WebRequest -Uri "$base/$f" -OutFile (Join-Path $dir $f) -UseBasicParsing
}
Write-Host "Files are in $dir. Review them if you like (authorized_keys = who may SSH in)."
if ($NoRun) { return }
$args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $dir 'bootstrap.ps1'))
if ($DryRun) { $args += '-DryRun' }
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) { & powershell.exe @args } else { Start-Process powershell.exe -ArgumentList ($args + '-NoExit') -Verb RunAs }
