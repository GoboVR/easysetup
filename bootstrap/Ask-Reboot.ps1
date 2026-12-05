<#
 EasySetup: ask "Restart now?" with a small Yes/No window. No answer for -TimeoutMin minutes (default 30) counts as Yes.
 Works from any context (first-logon, SSH): if this is not the user's desktop session it opens the window on the logged-in user's desktop through
 a one-off scheduled task. If nobody is logged in at the console, it just restarts after the timeout.
 Usage: Ask-Reboot.ps1 [-TimeoutMin 30] [-Title "..."]        (internal: -Show draws the window)
#>
param([int]$TimeoutMin = 30, [string]$Title = 'EasySetup is finished.', [switch]$Show)

function Show-Dialog {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $end = (Get-Date).AddMinutes($TimeoutMin)
    $f = New-Object Windows.Forms.Form
    $f.Text = 'EasySetup'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true; $f.FormBorderStyle = 'FixedDialog'
    $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.ClientSize = New-Object Drawing.Size(380, 130)
    $l = New-Object Windows.Forms.Label; $l.AutoSize = $false; $l.Location = '15,12'; $l.Size = '350,64'; $l.Font = New-Object Drawing.Font('Segoe UI', 10)
    $yes = New-Object Windows.Forms.Button; $yes.Text = 'Yes, restart now'; $yes.Location = '60,88'; $yes.Size = '130,30'; $yes.DialogResult = 'Yes'
    $no = New-Object Windows.Forms.Button; $no.Text = 'No, later'; $no.Location = '200,88'; $no.Size = '110,30'; $no.DialogResult = 'No'
    $f.Controls.AddRange(@($l, $yes, $no)); $f.AcceptButton = $yes; $f.CancelButton = $no
    $t = New-Object Windows.Forms.Timer; $t.Interval = 1000
    $tick = {
        $left = $end - (Get-Date)
        if ($left.TotalSeconds -le 0) { $f.DialogResult = 'Yes'; $f.Close(); return }
        $l.Text = "$Title`r`nRestart now?`r`nNo answer = automatic restart in {0:00}:{1:00}" -f [int][math]::Floor($left.TotalMinutes), $left.Seconds
    }
    $t.Add_Tick($tick); & $tick; $t.Start()
    $r = $f.ShowDialog(); $t.Stop()
    if ($r -eq 'Yes') { & shutdown.exe /r /t 5 /c 'EasySetup: restarting' }
}

if ($Show) { Show-Dialog; return }

# who is at the console?
$user = (Get-CimInstance Win32_ComputerSystem).UserName
$mine = [Environment]::UserInteractive -and ($env:USERNAME -and $user -and $user -like "*\$env:USERNAME")
if ($mine) { Show-Dialog; return }
if (-not $user) {
    Write-Host "Nobody is logged in at the console; restarting in $TimeoutMin min (cancel: shutdown /a)"
    & shutdown.exe /r /t ($TimeoutMin * 60) /c "EasySetup finished. Restarting in $TimeoutMin minutes. Cancel: shutdown /a"
    return
}
$self = Join-Path $env:ProgramData 'EasySetup\Ask-Reboot.ps1'
New-Item -ItemType Directory -Force (Split-Path $self) | Out-Null
Copy-Item $PSCommandPath $self -Force
$tn = 'EasySetupAskReboot'
$arg = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$self`" -Show -TimeoutMin $TimeoutMin -Title `"$Title`""
$act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
$pri = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes ($TimeoutMin + 10))
Register-ScheduledTask -TaskName $tn -Action $act -Principal $pri -Settings $set -Force | Out-Null
Start-ScheduledTask -TaskName $tn
Write-Host "Restart question shown to $user (auto-yes after $TimeoutMin min)."
