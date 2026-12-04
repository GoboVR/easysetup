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
