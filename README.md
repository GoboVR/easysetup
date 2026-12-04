# EasySetup

![License: MIT](https://img.shields.io/badge/license-MIT-green)
![Platform: Windows 11](https://img.shields.io/badge/platform-Windows%2011-0078D4?logo=windows11&logoColor=white)
![PowerShell](https://img.shields.io/badge/made%20with-PowerShell-5391FE?logo=powershell&logoColor=white)
![Mostly coded by Claude Code](https://img.shields.io/badge/mostly%20coded%20by-Claude%20Code-D97757)
![Last commit](https://img.shields.io/github/last-commit/GoboVR/easysetup)

> [!WARNING]
> **Mostly coded by Claude Code.** This project was written mostly by an AI coding assistant and only lightly reviewed by a human.
> It installs software and changes system settings, so read the scripts first and try them in a VM before running them on a PC you care about.

Small bootstrap for a fresh **Windows 11 IoT Enterprise LTSC 2024** install, so the rest of the setup can be done remotely.
It installs, in order: restore point -> **OpenSSH server** (key-only) -> **TightVNC** -> **Tailscale** -> **Steam**.
Config lives in `bootstrap/bootstrap.json` (nothing is hardcoded); an `offline\` folder next to the script is used before the network.

## Use
Tested one-liner (run in PowerShell or cmd; it asks for admin):
```
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/GoboVR/easysetup/f8bb8c28da94249f74d7253b506b2dc2815e6e8c/bootstrap/get.ps1))) -Ref f8bb8c28da94249f74d7253b506b2dc2815e6e8c"
```
General form:
Run as administrator (the launcher asks):
```
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/GoboVR/easysetup/<SHA>/bootstrap/get.ps1))) -Ref <SHA>"
```
Currently pinned (tested in the VM) commit: `f8bb8c28da94249f74d7253b506b2dc2815e6e8c`. Always pin to a commit; do not run `main` blindly. Or copy the `bootstrap/` folder to a USB stick and run `bootstrap.bat`.
Flags: `-DryRun` (print only), `-Offline` (never use the network), `-Config <path>`.

## IMPORTANT before you run it
- `bootstrap/authorized_keys` contains **the author's** SSH public key. Whoever holds that key can log in to the machine as administrator.
  **Replace it with your own public key** before use if you are not the author.
- Downloads are verified: SHA-256 pins (OpenSSH zip) and Authenticode signer checks (TightVNC, Tailscale, Steam).
  TightVNC/Tailscale hashes were recorded at first download (the vendors publish none); Steam is a rolling installer (signature only).
- Manual steps it cannot do: sign in to Tailscale and Steam. A random 8-character VNC password is written to the summary on the desktop.
- Edge is not touched, so you have a browser for those logins.

## Status
Tested only in a QEMU VM (see `docs/TEST-REPORT.md`); nothing has run on real hardware yet. See `docs/PLAN.md` for the roadmap.
`vm/` holds the test-VM scripts; `vm/answer/autounattend.xml` creates a throwaway `tester` account for the VM only.

MIT licensed.

## DriverBackup (run on the stock PC before wiping)
Copy `driverbackup/` to a USB stick and double-click `DriverBackup.bat` (or run `DriverBackup.ps1`). It saves every driver,
a device list, installed apps and the firmware Windows key (if any) into a `DriverBackup-<PC>-<date>` folder next to it.
Add `-WifiProfiles` to also save Wi-Fi passwords (clear text, keep private). After the reinstall:
`DriverBackup.ps1 -Restore <folder>`. It only reads from the system and changes nothing.

## Setup media for any PC (profiles)
The Acer setup is unchanged (`profiles/acer.json`, the default, and the tested `media/autounattend.xml`). For other devices make a profile
(see `profiles/generic.json`: account, timezone, language, edition or "" to be asked, which installs to include, optional
Windows 11 hardware-check bypass for old PCs) and generate the media files:

    python3 media/make-media.py profiles/generic.json out/          # copy out/* to the card root (Ventoy data partition or USB)
    media/build-custom-iso.sh win11.iso custom.iso profiles/generic.json   # or bake them into an ISO

Need a profile for a new device? Paste `profiles/NEW-PROFILE-PROMPT.md` into Claude Code.

Setup always stops at the disk screen so you pick the disk, and the account password is always blank (set it after).
