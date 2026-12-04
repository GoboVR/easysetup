#!/bin/bash
# EasySetup test VM: QEMU/KVM + swtpm (TPM 2.0) + OVMF Secure Boot. VNC on 127.0.0.1:5901, monitor socket vm/mon.sock
D=${VMDIR:-$HOME/easysetup-vm}; cd $D
[ -f disk.qcow2 ] || qemu-img create -f qcow2 disk.qcow2 60G
[ -f OVMF_VARS.fd ] || cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd OVMF_VARS.fd
mkdir -p tpm; swtpm socket --tpmstate dir=tpm --ctrl type=unixio,path=tpm/sock --tpm2 --daemon
BOOT="${1:-}"   # pass "install" to attach ISOs
EXTRA=()
[ "$BOOT" = install ] && EXTRA=(-drive file=ltsc2024.iso,media=cdrom,if=none,id=cd0,readonly=on -device ide-cd,drive=cd0,bus=ahci.1,bootindex=1 -drive file=answer.iso,media=cdrom,if=none,id=cd1,readonly=on -device ide-cd,drive=cd1,bus=ahci.2)
[ -n "${NONET:-}" ] && NET="-nic none" || NET="-netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device e1000e,netdev=n0"
exec qemu-system-x86_64 -name easysetup-test -machine q35,smm=on -accel kvm -cpu host -smp 4 -m 5G \
 -global driver=cfi.pflash01,property=secure,value=on \
 -drive if=pflash,format=raw,unit=0,file=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd,readonly=on \
 -drive if=pflash,format=raw,unit=1,file=OVMF_VARS.fd \
 -chardev socket,id=chrtpm,path=tpm/sock -tpmdev emulator,id=tpm0,chardev=chrtpm -device tpm-tis,tpmdev=tpm0 \
 -drive file=disk.qcow2,if=none,id=hd0,cache=unsafe,aio=threads,discard=unmap -device ahci,id=ahci -device ide-hd,drive=hd0,bus=ahci.0,bootindex=2 \
 "${EXTRA[@]}" ${FILES:+-drive file=$FILES,media=cdrom,if=none,id=cd2,readonly=on -device ide-cd,drive=cd2,bus=ahci.3} $NET -device qemu-xhci -device usb-tablet -device VGA \
 -vnc 127.0.0.1:1 -monitor unix:mon.sock,server,nowait -daemonize
