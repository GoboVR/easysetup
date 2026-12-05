# Prompt: build the custom ISO and put it on the Ventoy SD card

Paste everything below the line into a Claude Code session on the machine that has the repo.

---

Build the EasySetup custom Windows 11 ISO and copy it onto my Ventoy SD card. Repo: `~/easysetup` (read `README.md` and `media/` first).

**Rules (do not skip)**
- Ask me before any heavy build, and ask which machine to build on. Use `~/tmp`, never `/tmp`.
- Run long steps in the background and wait for the finished notification. Do not poll.
- **Never write to a disk until I have approved it.** Before the copy, show me exactly: the device (`lsblk -o NAME,SIZE,MODEL,TRAN,FSTYPE,LABEL,MOUNTPOINTS`), which partition is Ventoy's data partition, the free space, the files already on it, and the file you will add. Then wait for my yes. Copy a file only. Never format, partition, `dd`, or run Ventoy's installer on the card.
- If more than one removable disk shows up, or none is labelled Ventoy, stop and ask me which one.

**Steps**
1. Find the original ISO (`ltsc2024.iso`, Windows 11 IoT Enterprise LTSC 2024). Tell me where it is and check its size.
2. Ask me which profile: `acer` (default, account `Gobo`) or `generic`.
3. Build: `media/build-custom-iso.sh <orig.iso> <out.iso> [profile]`. It bakes in `autounattend.xml`, `easysetup\`, the bootstrap and DriverBackup.
4. Check the output: the file exists, it is larger than the original, and it has the boot entries (BIOS and UEFI; the second El Torito entry's platform byte is 0xEF). Show me the sha256.
5. Show me the SD card details (rule above) and wait for my approval.
6. Copy the ISO to the Ventoy data partition, run `sync`, then compare sha256 of the copy with the built file.
7. Unmount safely (`udisksctl unmount` and `power-off`), then tell me it is safe to remove.
8. Remind me: on the Acer, pick the ISO in the Ventoy menu. The setup asks me to choose the disk (no disk is wiped automatically) and I set my own Windows password. Ventoy's boot may need "Secure Boot" handled (enrol the key or turn Secure Boot off) if the menu will not load.
9. Ping me on Telegram when it is done or if you are blocked.
