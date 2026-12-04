#!/bin/bash
# Build answer.iso (test VM) or a folder to copy onto the install SD card root: autounattend.xml + easysetup\ (+ bootstrap copy).
# Usage: build-answer-iso.sh <outdir>   (then genisoimage -o answer.iso -J -r -V ANSWER <outdir> for the VM)
set -e; OUT="$1"; HERE="$(cd "$(dirname "$0")" && pwd)"
rm -rf "$OUT"; mkdir -p "$OUT/easysetup"
cp "$HERE/autounattend.xml" "$OUT/"
cp "$HERE"/easysetup/*.cmd "$OUT/easysetup/"
cp -r "$HERE/../bootstrap" "$OUT/easysetup/bootstrap"
