# EasySetup – PLAN (revised 2026-12-03)

## Scope change (user decision)
Original brief: one giant self-contained EasySetup.exe. **Now: bootstrap only.**
- Phase 1 (this repo): `DriverBackup` (run on stock Acer) + `bootstrap.bat` (Tailscale, OpenSSH server, VNC).
- Phase 2: Claude sets the PC up over SSH from the `jarvis` server using config-driven PowerShell scripts
  (`config/*.json`), one step at a time, re-checking after each reboot. No exe unless requested later.
- Read-only references: ROG Ally and Dell laptop are never modified; only used to see what the user runs.

## Test environment
- Host: parents' PC (`user@10.0.0.40`, Zorin 18.2, i7-7700T, 11 GB RAM, HDD, 729 GB free). Secure Boot is on there, so
  **QEMU/KVM** (signed in-kernel) + swtpm (TPM 2.0) + OVMF Secure Boot, not VirtualBox. VM: 4 cores, 5 GB RAM, 60 GB qcow2.
- ISO: `~/easysetup-vm/ltsc2024.iso` (Windows 11 IoT Enterprise LTSC 2024, copied from ROG Downloads).
- Snapshots: qcow2 internal snapshot `clean-install`; restore between runs. Screens via QEMU VNC (screenshots with `screendump`).
- Fallback host: ROG (VirtualBox 7.2.22), only while the user is not in VR.
- Never test destructive tweaks on ROG/Dell. Hardware-only steps (AMD driver, HAGS, PCVR) => "needs real-hardware test".

## Research findings (sources checked 2026-12-03)
| Topic | Finding | Confidence |
|---|---|---|
| Win11Debloat (Raphire) | `-Silent`, `-RunDefaults`, `-RunDefaultsLite` (no app removal), `-Sysprep`; some params removed in newer releases (`-RemoveAppsCustom`, `-RunAppsListGenerator`). Pin a release tag and re-read its wiki "Command-line Interface" before use. | medium |
| winutil (CTT) | Supports JSON config import for unattended run. Separate repo from the PowerShell profile (`ChrisTitusTech/powershell-profile`). Pin commits. | to verify in implementation |
| Edge removal | Scripts such as he3als/EdgeRemover keep WebView2 by default; cumulative updates re-install Edge unless blocked by policy (`EdgeUpdate` `InstallDefault=0`, `DoNotUpdateToEdgeWithChromium`). Final method chosen after VM test. | medium |
| winget on LTSC | Microsoft docs: sideload VCLibs + UI.Xaml + App Installer msixbundle with `Add-AppxPackage` (doc tested on Win10 LTSC 2021; verify on 2024 in VM). | medium |
| Store on LTSC | `wsreset -i` reported by community (Win10 LTSC); no official 2024 confirmation. Non-fatal step; test in VM. | low |
| yt-dlp GUI | **Parabolic** (Nickvision), winget `Nickvision.Parabolic` (listings show 2026.5.0, so it is actively released; Stacher has a paid tier, `yt-dlp-gui` was last released 2023). Pulls yt-dlp itself; Phase 2 `apps.json` key `ytdlpGui`. Verify with `winget show Nickvision.Parabolic` on the Acer. Open Video Downloader is dropped. | decided |
| Win7 Games | zip from win7games.com (403 to scripted download; user supplied a copy). v4.3 installer, SHA-256 matches vendor file `ae3ff402...4958ee`. Silent: `/SP- /SILENT`. Third-party => `verified:false`. | high |

## Config files (Phase 2)
`config/apps.json`, `tweaks.json`, `drivers.json`, `steam-games.json`, `profiles/*.json` (gaming-pc, ally, minimal). External overrides defaults.
Each app: id, name, category, winget, choco, url+silentArgs+sha256, postInstall, enabled, verified, offlineInstaller.

## Steam flow
1. Install Steam. 2. **Stop and wait for the user to sign in.** 3. Install games via `steam://install/<id>` from `steam-games.json`.
- From ROG: SteamVR 250820, Beat Saber 620980, Subnautica 264710, Batman Arkham Origins 209000, Vacation Simulator 726830,
  The Lab 450390, Thief Simulator VR 1019550, Demolish & Build VR 1736090, Moon Sweepers 5335510, Desktop+ 1494460.
- From Dell: Neon Beats 1064610, Project DIVA Mega Mix+ 1761390, FNAF 319510, Geometry Dash 322170, Bongo Cat 3419430,
  Silly Linguine Cat Simulator 4368350. (Skip Proton/Linux runtime, Steamworks redist.)

## App deltas from the ROG survey (user decisions)
Add: BSManager, VB-Audio Cable, osu!(lazer), Uranium, RecFlare, Vanilla Launcher (Rec Room remake), IrfanView (photo app,
needed on IoT), VMware Workstation Pro (free for personal use; `winget install -e --id VMware.WorkstationPro`, confirmed by user; replaces VirtualBox, which is dropped), Flow Launcher + Everything (instead of EverythingToolbar), Nilesoft Shell, Parabolic, Rust (rustup), Inno Setup, fastfetch, Unity Editor via Unity Hub CLI, Win7 Games.
Skip: Mega Mix+ Mod Manager (user's own), Rec Room Legacy, Synthesizer V (user installs), MetaXRSimulator (via Unity).
Minecraft = Prism Launcher. - BSManager: winget `Zagrios.BSManager` (verified on ROG 2026-12-03, v1.6.0, GPL-3.0, github.com/Zagrios/bs-manager; site bsmanager.io).
- Uranium, RecFlare, Vanilla Launcher: only distributed via their Discords => **manual**, listed in the final TODO checklist (user downloads them; optional `offline/` drop-in with `enabled:false` entries).

## Deliverables (reduced)
repo + README + CHANGELOG + LICENSE, DriverBackup (PowerShell/bat first), bootstrap.bat, config schema + tests for config
parsing/dedupe/resume state, docs/TWEAKS.md (VBS/HVCI trade-offs), docs/TEST-REPORT.md with VM screenshots, list of
unautomatable items. Everything local until the user approves a GitHub push (squash to one commit for first push, GoboVR).

## Next steps
1. Finish ISO copy; create VM; install LTSC; snapshot `clean-install`.
2. Write + test `bootstrap.bat` in VM (OpenSSH, Tailscale needs auth key/login: manual TODO, VNC).
3. Write `DriverBackup` script; dry-run on VM.
4. Research remaining open items (yt-dlp GUI, Edge method, Unity Hub CLI, Uranium/RecFlare sources).
5. Phase 2 scripts + configs, tested in VM.

## Update 2026-12-04: bootstrap scope and order
- Bootstrap steps (all VM-tested): restore point -> OpenSSH (key-only) -> TightVNC -> Tailscale -> **Steam** (installed, user signs in).
- **Edge is not removed by the bootstrap.** Edge is the browser for the Tailscale login (and Steam sign-in). Remove Edge only in Phase 2,
  AFTER Waterfox is installed, Tailscale is signed in and Steam is signed in. Waterfox as default browser: log the manual step if not scriptable.
- Install media: autounattend for the Acer (user `Gobo`, blank password, auto-logon, Eastern time, en-US, user picks the disk), bootstrap
  at first logon; FAT32 card with split install.wim (wimlib). Test the answer file in the VM before writing the card.
