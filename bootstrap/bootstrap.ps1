<#
 EasySetup bootstrap: restore point -> OpenSSH server (key-only access) -> TightVNC -> Tailscale -> Steam. Never touches Edge (needed as the browser for the Tailscale login).
 Idempotent and re-runnable. Config: bootstrap.json next to this script. Offline files: .\offline\
 Params: -DryRun (print only), -Offline (never use the network), -NoReboot (skip the final restart), -Config <path>
 At the end a small Yes/No window asks to restart (bootstrap.json reboot.enabled / promptTimeoutMin, default 30 min; no answer = yes). No question if a step FAILED.
#>
param([switch]$DryRun, [switch]$Offline, [switch]$NoReboot, [string]$Config)
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
$root = $PSScriptRoot
if (-not $Config) { $Config = Join-Path $root 'bootstrap.json' }
$cfg = Get-Content $Config -Raw | ConvertFrom-Json
$logDir = Join-Path $env:ProgramData 'EasySetup\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logFile = Join-Path $logDir "bootstrap-$stamp.log"
Start-Transcript -Path $logFile -Force | Out-Null
$results = [System.Collections.Generic.List[object]]::new()
$todo = [System.Collections.Generic.List[string]]::new()
$work = Join-Path $env:ProgramData 'EasySetup\work'
New-Item -ItemType Directory -Force -Path $work | Out-Null

# Write-Host, NOT output: PowerShell functions return everything written to the output stream, which corrupted return values.
function Log($m) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m) }
function Step($name, [scriptblock]$body) {
    Log "=== $name"
    try {
        $r = & $body
        if (-not $r) { $r = 'ok' }
        $results.Add([pscustomobject]@{ Step = $name; Status = $(if ($r -like 'skip*') { 'SKIPPED' } else { 'OK' }); Detail = "$r" })
    } catch {
        Log "FAILED: $($_.Exception.Message)"
        $results.Add([pscustomobject]@{ Step = $name; Status = 'FAILED'; Detail = $_.Exception.Message })
    }
}
# Offline folder first, then network (unless -Offline). Verifies SHA-256 (and Authenticode signer when given).
function Get-Installer($spec) {
    $off = Join-Path $root "offline\$($spec.fileName)"
    $dest = Join-Path $work $spec.fileName
    if (Test-Path $off) { $dest = $off; Log "using offline file $off" }
    elseif (-not (Test-Path $dest)) {
        if ($Offline) { throw "$($spec.fileName) missing from offline\ and -Offline is set" }
        if ($DryRun) { Log "DRYRUN would download $($spec.url)"; return $null }
        Log "downloading $($spec.url)"
        Invoke-WebRequest -Uri $spec.url -OutFile $dest -UseBasicParsing
    }
    if ($DryRun -and -not (Test-Path $dest)) { return $null }
    $h = (Get-FileHash $dest -Algorithm SHA256).Hash.ToLower()
    if ($spec.sha256 -and $h -ne $spec.sha256.ToLower()) { Remove-Item $dest -Force -ErrorAction SilentlyContinue; throw "SHA-256 mismatch for $($spec.fileName): got $h" }
    if ($spec.signer) {
        $sig = Get-AuthenticodeSignature $dest
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch $spec.signer) { throw "Authenticode check failed for $($spec.fileName): $($sig.Status) / $($sig.SignerCertificate.Subject)" }
        Log "signature OK: $($sig.SignerCertificate.Subject)"
    }
    return $dest
}
function Set-FwRule($name, $port, $remote) {
    Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    New-NetFirewallRule -DisplayName $name -Direction Inbound -Protocol TCP -LocalPort $port -Action Allow -Profile Any -RemoteAddress ($remote -split ',') | Out-Null
}

Log "EasySetup bootstrap  DryRun=$DryRun Offline=$Offline  config=$Config"
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator' }

Step 'restore-point' {
    if (-not $cfg.restorePoint) { return 'skip: disabled' }
    if ($DryRun) { return 'skip: dry-run' }
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -Type DWord
    Checkpoint-Computer -Description "EasySetup bootstrap $stamp" -RestorePointType MODIFY_SETTINGS
    'restore point created'
}

Step 'openssh-server' {
    if (-not $cfg.openssh.enabled) { return 'skip: disabled' }
    $svc = Get-Service sshd -ErrorAction SilentlyContinue
    if (-not $svc) {
        if ($DryRun) { return 'skip: dry-run (would install OpenSSH server)' }
        $ok = $false
        function Install-Capability {
            # Windows capability download can hang on LTSC (no Windows Update source): run it in a job with a timeout.
            Log "trying Windows capability OpenSSH.Server (timeout $($cfg.openssh.capabilityTimeoutSec)s)"
            $job = Start-Job { Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' }
            if (Wait-Job $job -Timeout $cfg.openssh.capabilityTimeoutSec) { Receive-Job $job | Out-Null } else { Stop-Job $job; Log 'capability install timed out' }
            Remove-Job $job -Force
            return ($null -ne (Get-Service sshd -ErrorAction SilentlyContinue))
        }
        if ($cfg.openssh.preferWindowsCapability -and -not $Offline) { $ok = Install-Capability }
        if (-not $ok) {
            try {
                $zip = Get-Installer $cfg.openssh.fallback
                $dst = Join-Path $env:ProgramFiles 'OpenSSH'
                $tmp = Join-Path $work 'openssh-x'; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
                Expand-Archive $zip -DestinationPath $tmp -Force
                New-Item -ItemType Directory -Force $dst | Out-Null
                Copy-Item (Join-Path $tmp '*\*') $dst -Recurse -Force
                & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dst 'install-sshd.ps1') | Out-Host
                $ok = ($null -ne (Get-Service sshd -ErrorAction SilentlyContinue))
            } catch { Log "zip install failed: $($_.Exception.Message)" }
        }
        if (-not $ok -and -not $cfg.openssh.preferWindowsCapability -and -not $Offline) { $ok = Install-Capability }
        if (-not $ok) { throw 'could not install OpenSSH server (zip and Windows capability both failed)' }
    }
    Set-Service sshd -StartupType Automatic
    Start-Service sshd -ErrorAction Stop
    if ((Get-Service sshd).Status -ne 'Running') { throw 'sshd is not running after Start-Service' }
    Set-Service ssh-agent -StartupType Disabled -ErrorAction SilentlyContinue
    $kf = Join-Path $root $cfg.openssh.authorizedKeysFile
    if (-not (Test-Path $kf)) { throw "authorized keys file missing: $kf (SSH would have no way in)" }
    $dstKeys = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
    $new = Get-Content $kf | Where-Object { $_ -match '^(ssh-|ecdsa-|sk-)' }
    $have = if (Test-Path $dstKeys) { Get-Content $dstKeys } else { @() }
    $merged = @($have) + @($new | Where-Object { $have -notcontains $_ }) | Where-Object { $_ }
    Set-Content -Path $dstKeys -Value $merged -Encoding ascii
    icacls $dstKeys /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F' | Out-Null
    Set-FwRule 'EasySetup SSH (LAN+Tailscale)' 22 $cfg.openssh.allowedRemote
    Get-NetFirewallRule -DisplayName 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue | Disable-NetFirewallRule
    "sshd running; $(@($new).Count) key(s) installed; port 22 limited to $($cfg.openssh.allowedRemote)"
}

Step 'tightvnc' {
    if (-not $cfg.vnc.enabled) { return 'skip: disabled' }
    $pw = $cfg.vnc.passwordFromConf
    $generated = $false
    if (-not $pw) { $pw = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 8 | ForEach-Object { [char]$_ }); $generated = $true }
    if ($pw.Length -gt 8) { $pw = $pw.Substring(0, 8); Log 'VNC password truncated to 8 characters (VNC auth limit)' }
    $installed = Get-Service tvnserver -ErrorAction SilentlyContinue
    if (-not $installed) {
        $msi = Get-Installer $cfg.vnc.installer
        if ($DryRun) { return 'skip: dry-run' }
        $args = "/i `"$msi`" /quiet /norestart ADDLOCAL=Server SET_USEVNCAUTHENTICATION=1 VALUE_OF_USEVNCAUTHENTICATION=1 SET_PASSWORD=1 VALUE_OF_PASSWORD=$pw SET_USECONTROLAUTHENTICATION=1 VALUE_OF_USECONTROLAUTHENTICATION=1 SET_CONTROLPASSWORD=1 VALUE_OF_CONTROLPASSWORD=$pw"
        $p = Start-Process msiexec.exe -ArgumentList $args -Wait -PassThru
        if ($p.ExitCode -notin 0, 3010) { throw "TightVNC msiexec exit code $($p.ExitCode)" }
        if ($generated) { $todo.Add("VNC password (generated, 8 chars): $pw  -> change it when convenient") }
    } else { Log 'TightVNC already installed (password left unchanged)' }
    Set-Service tvnserver -StartupType Automatic -ErrorAction Stop
    Start-Service tvnserver -ErrorAction Stop
    if ((Get-Service tvnserver).Status -ne 'Running') { throw 'tvnserver is not running' }
    Set-FwRule 'EasySetup VNC (LAN+Tailscale)' 5900 $cfg.vnc.allowedRemote
    'TightVNC server running on 5900'
}

Step 'tailscale' {
    if (-not $cfg.tailscale.enabled) { return 'skip: disabled' }
    $ts = Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'
    if (-not (Test-Path $ts)) {
        $msi = Get-Installer $cfg.tailscale.installer
        if ($DryRun) { return 'skip: dry-run' }
        $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /quiet /norestart TS_NOLAUNCH=true" -Wait -PassThru
        if ($p.ExitCode -notin 0, 3010) { throw "Tailscale msiexec exit code $($p.ExitCode)" }
    }
    if ($DryRun) { return 'skip: dry-run' }
    if ($cfg.tailscale.authKey) {
        & $ts up --authkey $cfg.tailscale.authKey --unattended | Out-Host
        'Tailscale installed and joined with auth key'
    } else {
        $todo.Add('Tailscale: sign in. Run  "C:\Program Files\Tailscale\tailscale.exe" up  (or click the tray icon) and approve the login in a browser, or put an auth key in bootstrap.json and re-run.')
        'Tailscale installed; login still needed (TODO)'
    }
}

Step 'steam' {
    if (-not $cfg.steam.enabled) { return 'skip: disabled' }
    $dir = if ($cfg.steam.installDir) { $cfg.steam.installDir } else { Join-Path ${env:ProgramFiles(x86)} 'Steam' }
    $exe = Join-Path $dir 'steam.exe'
    if (-not (Test-Path $exe)) {
        $setup = Get-Installer $cfg.steam.installer
        if ($DryRun) { return 'skip: dry-run' }
        $a = @('/S'); if ($cfg.steam.installDir) { $a += "/D=$($cfg.steam.installDir)" }   # NSIS: /D must be last
        $p = Start-Process -FilePath $setup -ArgumentList $a -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "SteamSetup exit code $($p.ExitCode)" }
        if (-not (Test-Path $exe)) { throw "steam.exe not found at $exe after install" }
    }
    # Steam is NOT launched here: this script runs elevated and Steam should not run as admin.
    $todo.Add('Steam: open Steam from the desktop/Start menu and sign in (first start downloads its own update). Games are queued in steam-games.json for after login.')
    "Steam installed at $dir (sign-in is a manual TODO)"
}

$ips = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^(127|169)\.' }).IPAddress -join ', '
$summary = @("EasySetup bootstrap summary  $(Get-Date)", "Computer: $env:COMPUTERNAME   IPs: $ips", '')
$summary += $results | ForEach-Object { "{0,-8} {1,-16} {2}" -f $_.Status, $_.Step, $_.Detail }
$summary += '', 'TODO (manual):'
if ($todo.Count) { $summary += $todo | ForEach-Object { "  [ ] $_" } } else { $summary += '  (none)' }
$summary += '', "Log: $logFile"
$summary | Out-Host
if (-not $DryRun) {
    $sumFile = Join-Path $env:PUBLIC 'Desktop\EasySetup-Bootstrap-Summary.txt'
    $summary | Set-Content $sumFile -Encoding utf8
    $results | ConvertTo-Json | Set-Content (Join-Path $logDir "bootstrap-$stamp.result.json") -Encoding utf8
}
Stop-Transcript | Out-Null
if (-not $DryRun) { try { Copy-Item $logFile $root -Force -ErrorAction Stop } catch { } }   # fails quietly when running from a read-only CD
$failed = $results.Status -contains 'FAILED'
$rb = $cfg.reboot
if (-not $DryRun -and -not $NoReboot -and -not $failed -and $rb -and $rb.enabled) {
    $min = if ($rb.promptTimeoutMin) { [int]$rb.promptTimeoutMin } else { 30 }
    Write-Host "Asking whether to restart (auto-yes after $min min)"
    & (Join-Path $root 'Ask-Reboot.ps1') -TimeoutMin $min -Title 'EasySetup bootstrap is finished.'
}
if ($failed) { exit 1 } else { exit 0 }
