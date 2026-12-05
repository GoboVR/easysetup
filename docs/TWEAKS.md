# Tweaks: what EasySetup applies (picked from WinUtil's list)
Source: every tweak in ChrisTitusTech/winutil `config/tweaks.json` (reviewed 2026-12-04). Target: the Acer desktop (gaming, VR dev, Rust/Unity), LTSC 2024.
Principle: use what is clearly safe and useful; skip anything that breaks features, hides things, or is just taste. Every applied tweak gets a restore point first.
Status: this is the decision list. `config/tweaks.json` is the machine-readable copy the Phase 2 script will read.

## USE (default on)
| WinUtil tweak | Why |
|---|---|
| Restore Point - Create | Cheap undo for everything below. |
| Telemetry - Disable | Policy `AllowTelemetry=0` + stop DiagTrack/dmwappush + the telemetry scheduled tasks. On LTSC this is the "Security" level, nothing breaks. |
| Activity History - Disable | Stops uploading app/doc history. Clipboard history stays. |
| Location Tracking - Disable | Desktop PC, no use for it. |
| ConsumerFeatures - Disable | No promoted app installs / suggestions. |
| Delivery Optimization - Disable | Stops uploading updates to strangers over your bandwidth. Your own updates still download normally. |
| WPBT - Disable | Windows Platform Binary Table lets the PC vendor (Acer) run its own program at every boot (bloat/"Acer Care Center" injection). Worth blocking on an Acer. |
| Prevent Device Companion Apps | No vendor apps auto-installed when you plug in hardware (headsets, controllers). |
| File Explorer Automatic Folder Discovery - Disable | Fixes slow folders with many files (game/Unity folders). |
| End Task With Right Click | Handy for hung games/VR apps. |
| Windows AI - Disable And Remove | Mostly N/A on LTSC; harmless if the packages are absent. |
| Start Menu Bing Search - off | No web results in Start search. |
| File Extensions - show | Safer (see `.exe` disguised as `.png`). |
| Long Paths - enable | Rust/Unity/Node paths over 260 chars. |
| Sticky Keys - off | Stops the popup when mashing Shift in games. |
| Ultimate Performance power plan | Desktop, plugged in. |
| Teredo - Disable | Unused IPv6 tunnel, no downside. |
| Temporary Files - Remove, Disk Cleanup - Run | `scripts/Clean-Windows.ps1`: quick (temp + update cache) by default, the slow cleanmgr/DISM part only with `-Full`. |
| Microsoft Edge - Remove | Already in `scripts/Remove-Edge.ps1`; runs last (after Waterfox + logins). Makes "Edge - Debloat" unnecessary. |

## Decided by you (2026-12-04)
| Tweak | Decision |
|---|---|
| OneDrive - Remove | **Use.** |
| Hibernation - Disable | **Use** (desktop). |
| Dark Theme, Hidden Files (show) | **Use.** |
| Mouse Acceleration - off | Not picked, skipped. |
| Right-Click Menu Previous Layout | **Skip: you use Nilesoft Shell for the context menu** (add it to Phase 2 `apps.json`; winget id to verify). |
| Home and Gallery, Num Lock, Taskbar alignment/search/task-view | Not picked, skipped. |

## SKIP (and why)
| Tweak | Why not |
|---|---|
| Services - Set to Manual | Hand-picked list of services; can break things subtly (print, search, updates). Not worth it on a 16 GB desktop. |
| IPv6 - Disable / IPv4 preferred | Breaks some apps and tunnels (Tailscale uses its own, but not worth the risk). |
| Windows Search Indexing - Disable | Search becomes slow; SSD already copes. |
| Storage Sense - Disable | Leave Windows' own cleanup alone. |
| Disable Reserved Storage | Only helps small disks; 1 TB SSD here. |
| Background Apps - Disable | Little to gain; can break notifications. |
| svchost splitting, Visual Effects best performance, Multiplane Overlay, Game Mode, S0/S3 sleep, Lock screen, Notifications/Calendar disable, Window snapping | Side effects or already fine. |
| BitLocker - Disable | Local account install does not auto-encrypt; we'll just check `manage-bde -status` instead. |
| UTC time | Only for dual boot. |
| Edge - Debloat | Pointless once Edge is removed. |
| O&O ShutUp10++ | Closed-source 82 MB download on every run; we replicate the useful bits ourselves. |
| Brave, Razer, Logitech, Adobe blocks, RDP warnings, DNS | You don't use / not wanted (Adobe block edits the hosts file). |

## Optional: Microsoft Store
LTSC has no Store. `scripts/Install-Store.ps1` adds it with `wsreset -i` (unsupported by Microsoft; may break on updates). Off by default: profile key `"microsoftStore": true` turns it on in Phase 2. Nothing in `config/apps.json` needs it.
