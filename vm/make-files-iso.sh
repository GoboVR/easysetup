#!/bin/bash
# on the test host: pack ~/easysetup-vm/files/ into files.iso (attached with FILES=files.iso ./start-vm.sh)
cd ~/easysetup-vm && genisoimage -quiet -o files.iso -J -r -V FILES files/
