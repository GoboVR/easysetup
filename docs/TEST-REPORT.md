# Test report (in progress)

Environment: QEMU/KVM VM on the parents' PC (Zorin), Windows 11 IoT Enterprise LTSC 2024 (build 26100.1742),
TPM 2.0 (swtpm) + Secure Boot (OVMF), 4 vCPU / 5 GB RAM / 60 GB, snapshot `clean-install`. Screens in `docs/screens/`.

## bootstrap (2026-12-04)
| Run | Result | Notes |
|---|---|---|
| 1 | not run | admin check always failed: `IsInRole('Administrator')` (string) never matches the Administrators group; fixed with `WindowsBuiltInRole` |
| 2 | FAIL | `Log` wrote to the output stream and polluted function return values: OpenSSH zip path error, msiexec 1603 for TightVNC/Tailscale, false OK for OpenSSH. Fixed (`Write-Host`), services now verified. |
| 3 | PASS | restore point OK, OpenSSH (hash-pinned zip, key-only, firewall LAN+Tailscale), TightVNC OK (Authenticode + SHA-256), Tailscale installed (login = manual TODO). Re-run (idempotency) PASS: nothing reinstalled, VNC password untouched. |

Other findings: Windows capability `OpenSSH.Server` hangs on LTSC without a Windows Update source -> zip first, capability fallback with timeout.
Test host: VM disk on an HDD needed `cache=unsafe` (boot 12 min -> <1 min).

## Not yet tested
- offline mode (`-Offline`, `offline\` folder), -DryRun, behaviour without network
- revert path, reboot-resume (not needed in bootstrap-only scope)
- real hardware: everything (needs real-hardware test on the Acer)

## Install media answer file (2026-12-04, fresh VM `easysetup-vm2`, TPM 2.0 + Secure Boot)
PASS. Installed from the LTSC ISO + `media/` answer CD with no input except choosing the disk:
- Skips language/keyboard/EULA/product-key pages; stops only at "Select location" (user picks the disk). Edition chosen by name `Windows 11 IoT Enterprise LTSC` (ISO has 3 editions: Enterprise LTSC, IoT Enterprise LTSC, IoT Enterprise Subscription LTSC; **index 1 is NOT IoT**, so the earlier bootstrap VM runs were on Enterprise LTSC).
- Verified over SSH as `Gobo` (key login): Eastern Standard Time, en-US / US keyboard (0409:00000409), `Gobo` is an Administrator with PasswordRequired=False, `Set-My-Password.cmd` on the Public Desktop.
- Bootstrap ran at first logon from the media (`first-logon.cmd`): restore point, OpenSSH, TightVNC, Tailscale, Steam all OK; sshd + tvnserver running; steam.exe present.
Not tested: the Set-My-Password shortcut interaction (needs a human to type), SD card (FAT32, split wim), real hardware.
Setup quirk: sending keys too early or in bursts to the Setup screens can look like a hang; wait for the page, then one keypress.

## DriverBackup + custom ISO (2026-12-04)
- DriverBackup: PASS in VM2 (backup of the 2 third-party drivers, devices/apps/systeminfo/OEM-key files, `-Restore` re-adds them). Only a tiny driver set in a VM; real hardware untested.
- Custom ISO (`media/build-custom-iso.sh`): PASS in a fresh VM (VM3) with NO separate answer media. Boots (UEFI, Secure Boot), answer file is picked up from the ISO root, stops only at disk selection, then first-logon bootstrap ran from `D:\easysetup` on the ISO: all 5 steps OK, `Gobo` PasswordRequired=False.
- Build gotchas: xorriso can't read the ISO's UDF-only files (use 7z), output must be UDF (>4 GB wim), genisoimage lacks `-eltorito-platform` so the EFI entry's platform ID is patched to 0xEF. First boot of an empty disk needs a keypress at "Press any key to boot from CD".

## Generic profile (2026-12-04, fresh VM, `profiles/generic.json` baked into an ISO)
PASS. Edition empty -> Setup showed the "Select Image" picker (took the first, Enterprise LTSC); account `User` (blank password), Eastern time; answer file and `D:\easysetup` found on the ISO. Bootstrap honoured the toggles: restore point + OpenSSH OK; TightVNC, Tailscale, Steam SKIPPED (disabled); Steam not installed. Not exercised: the hardware-check bypass (the VM has TPM + Secure Boot), a non-US locale.
Note: spamming Space at the "press any key" prompt can hit the Setup "Support" link later and show an "Unable to open link" dialog; harmless, press Enter.

## Phase 2 pieces (2026-12-04, VM3 = Enterprise LTSC, generic profile)
- `scripts/Remove-Edge.ps1` (WinUtil method): PASS with `-SkipChecks`. msedge.exe + uninstall entry gone, WebView2 kept. Uninstaller exit code 19 even on success, so success is judged by files. Without Waterfox/Tailscale/Steam login it refuses (tested). A Store-package registration `Microsoft.MicrosoftEdge.Stable` remained (not investigated). Not re-run after the last dry-run tweak.
- `scripts/Clean-Windows.ps1`: `cleanmgr /VERYLOWDISK` + DISM ran 8+ minutes and was killed, so the deep clean is now `-Full` only; the default (temp + update cache) takes ~2 s. The "MB freed" figure is noisy while other things write to the disk.
- winget is NOT part of LTSC. Getting it in (App Installer msixbundle + deps from github.com/microsoft/winget-cli) over SSH: `Add-AppxProvisionedPackage` reported "Install failed", `Add-AppxPackage` gave 0x80070005 (access denied), a SYSTEM scheduled task never ran; yet `winget.exe` v1.29.380 was present afterwards. **Which attempt actually installed it is unknown**, so the Phase 2 winget bootstrap step is still unproven and needs a clean re-test.
- `winget show` on 14 ids: 12 found; `VMware.WorkstationPro` not in the catalog (manual TODO) and `IrfanView.IrfanView` wrong (right id `IrfanSkiljan.IrfanView`).
- `scripts/Install-Apps.ps1` + `config/apps.json`: Everything, Flow Launcher, Nilesoft Shell, Parabolic, fastfetch all installed silently OK (downloads took ~10 min total in the VM). Other apps not yet installed in a test.

## winget on a CLEAN LTSC (2026-12-04, VM1 snapshot + bootstrap, over SSH as a normal admin user)
PASS: `Add-AppxProvisionedPackage` with Microsoft's App Installer bundle + dependencies + license -> PROVISION-OK, `winget.exe` 1.29.380 present, `winget show` works by full path. This answers the earlier open question: the earlier "Install failed" was most likely Windows servicing (TiWorker) being busy right after the cleanup/DISM runs (likely, not proven); a retry loop is in `scripts/Install-Winget.ps1`. `Add-AppxPackage` over SSH gives 0x80070005 (do not use). `Install-Apps.ps1` now calls it automatically when winget is missing. The script itself (with signature check and retries) has not been run end to end yet.

## Optional Microsoft Store (2026-12-04, clean LTSC VM, over SSH)
PASS: `scripts/Install-Store.ps1` (`wsreset -i`) installed `Microsoft.WindowsStore 22610.1401.18.0` in about 2.5 minutes. Not checked: that the Store opens/appears in Start, sign-in, installing an app through it, `winget` `msstore` source after it, or surviving a Windows update.

## VMware Workstation Pro silent install (2026-12-04, VM3, nested-less, installer VMware-Workstation-Full-26H1-25388281.exe = 26.0.0)
PASS: `/s /v"/qn EULAS_AGREED=1 AUTOSOFTWAREUPDATE=0"` exit code 0, MSI "installation success or error status: 0", uninstall entry "VMware Workstation 26.0.0", `VMware NAT Service` running, files under `C:\Program Files\VMware\VMware Workstation`. The exe is validly Authenticode-signed by Broadcom Inc. `/?` prints nothing (no help). Not tested: running VMs (the test VM has no nested virtualization), a reboot, whether it asks for a license in the GUI.

## VB-Cable silent install + restart prompt (2026-12-04, VM3)
- VB-Audio Cable (`VBCABLE_Driver_Pack45.zip`, `VBCABLE_Setup_x64.exe -i -h`): PASS. Exit 0 in ~20 s, 4 VB-Audio devices OK. Download not hash-pinned (no vendor hash).
- `bootstrap/Ask-Reboot.ps1` (Yes/No window, no answer = yes after 30 min; used at the end of bootstrap and Install-Apps): run over SSH it opens the window on the console user's desktop via a one-off scheduled task (PASS; the first version with `schtasks /create` failed, fixed by using `Register-ScheduledTask`). Esc = No: no restart (PASS). No answer for the timeout (tested with 1 min): VM restarted by itself (PASS). NOT tested: Yes button click, the nobody-logged-in path (plain `shutdown /r /t`), and the real first-logon run of the bootstrap ending in the prompt. The window can take a few seconds to appear.

## Apply-Tweaks (2026-12-04, VM3, LTSC, as an admin user over SSH)
PASS after one fix. First run: 20 of 23 tweaks FAILED with "String does not contain a method named Add" because my internal change list `$script:undo` was the same PowerShell variable as the `-Undo` string parameter (variable names are case-insensitive, and the typed parameter turned the list into a string); renamed to `$script:changes`. Second run: dry-run clean; real run 23/23 OK; values verified before/after (AllowTelemetry 0, consumer features off, WPBT off, extensions shown, hidden files shown, dark theme, long paths on, Bing search off, DiagTrack Disabled, Ultimate Performance active); `-Undo` restored every registry value and the DiagTrack start mode. Not undone by design: Ultimate Performance power plan, hibernation off, OneDrive removal (OneDrive was not installed in the test VM, so that part is unexercised), Edge. Not tested: `remove-edge` through this script (tested standalone), a reboot afterwards, and the Explorer restart on a real desktop.

## Unity Hub (2026-12-04, VM3)
- winget `Unity.UnityHub` 4.0.2 installs as an MSIX app (package `UnityTechnologies.UnityHub_4.0.2.65535_x64__2vrhnee42bhxm`, alias `%LOCALAPPDATA%\Microsoft\WindowsApps\unityhub.exe`), NOT to `C:\Program Files\Unity Hub`, so `scripts/Install-Unity.ps1` looked in the wrong place.
- Hub 4.0.2 no longer runs `-- --headless install`: it prints that the headless commands moved to the standalone **Unity CLI** (`unity install`, `unity editors`, `unity install-path`, `unity install-modules`), installed with `irm https://unity.com/install.ps1 | iex`.
- I downloaded and read that installer (21 KB): it fetches `unity.exe` from Unity's CDN, checks its SHA-256 against the manifest on the same CDN, adds `%LOCALAPPDATA%\Unity\bin` to the user PATH, and, unless `UNITY_CLI_SKIP_SETUP=1` or `CI` is set, also installs Unity "skills" into AI agent clients. Running it in the VM was NOT done (blocked by the auto-mode permission check; waiting on the user's decision). `scripts/Install-Unity.ps1` therefore still targets the old Hub CLI and is out of date.
- 2026-12-04 (later): with your OK, ran Unity's reviewed installer in VM3 (`UNITY_CLI_SKIP_SETUP=1`), then `Install-Unity.ps1` for real. **Unity 6000.3.25f1 + android, android-sdk-ndk-tools, OpenJDK, windows-il2cpp installed OK** (~7.4 GB download, ~1 hour in the VM) at `C:\Program Files\Unity\Hub\Editor\6000.3.25f1`. JDK module id is `android-open-jdk-17.0.18+8`. Not tested: opening a project / license activation.
