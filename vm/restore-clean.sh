#!/bin/bash
# Restore the VM to the clean-install snapshot (run on the test host, VM must be off)
cd ~/easysetup-vm && qemu-img snapshot -a clean-install disk.qcow2 && cp OVMF_VARS.clean OVMF_VARS.fd && rm -rf tpm && tar xzf tpm.clean.tgz
