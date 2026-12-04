# Prompt: make an EasySetup profile for a new device

Paste everything below the line into Claude Code, run from this repo (`easysetup/`). Fill in the `<...>` bits or leave them and let Claude ask.

---

I want a new EasySetup install profile for a new device. Read `README.md`, `profiles/generic.json`, `profiles/acer.json` and `media/make-media.py` first.

Device: <name / model, e.g. "Lenovo ThinkPad T14, Windows 11 Pro">
Windows ISO I'll use: <edition name(s) in it, or "not sure, leave edition empty so Setup asks">
Account name: <e.g. "Sam">   Timezone: <Windows timezone id, e.g. "Pacific Standard Time">   Language/keyboard: <e.g. en-US / US>
Old or unsupported hardware (no TPM / Secure Boot / small RAM)? <yes/no, if yes set bypassHardwareChecks true>
Install in the first-logon bootstrap: <openssh / vnc / tailscale / steam: which ones>
Ship DriverBackup on the media: <yes/no>

Do this:
1. Create `profiles/<short-device-name>.json` modelled on `profiles/generic.json`. Keep the `_comment`. Valid timezone ids come from `tzutil /l` on Windows; use `edition` only if I gave an exact image name, otherwise leave it "".
2. Run `python3 media/make-media.py profiles/<short-device-name>.json /home/jarvis/tmp/profile-check` and show me what it printed. Check the XML parses and that the account, timezone and install toggles in the output match what I asked for. Delete the check folder afterwards.
3. Do NOT put passwords, Tailscale auth keys or any other secrets in a profile. The account password stays blank and I set it myself. Setup must keep stopping at the disk screen (no DiskConfiguration, no auto-wipe).
4. Do not build or write any ISO or SD card, and do not push to GitHub. Ask me first. If I do want a test, offer to boot it in the QEMU VM (see `vm/` and `docs/TEST-REPORT.md`).
5. Tell me anything unusual about this device (e.g. a Wi-Fi-only machine needs drivers saved with `driverbackup/DriverBackup.ps1` first, or an edition name that may not match).
