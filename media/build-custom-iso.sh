#!/bin/bash
# Build a custom LTSC ISO with autounattend.xml + easysetup\ at its root (no separate answer media needed).
# Usage: build-custom-iso.sh <original.iso> <output.iso> [profile.json]   Needs: 7z, genisoimage, python3. ~10 GB scratch space.
# Notes (learned the hard way):
#  - xorriso can't read this ISO's real files (they live in the UDF layer; the ISO9660 tree only has README.TXT), so 7z extracts it.
#  - install.wim is >4 GB, so the output must be UDF (genisoimage -udf); xorriso's mkisofs mode has no UDF.
#  - this genisoimage has no -eltorito-platform, so the 2nd boot entry is written as platform 0 and patched to 0xEF (UEFI) below.
set -e; IN="$1"; OUT="$2"; HERE="$(cd "$(dirname "$0")" && pwd)"; W="$(mktemp -d "${TMPDIR:-$HOME}/isobuild.XXXXXX")"
7z x -y -o"$W/x" "$IN" >/dev/null
"$HERE/build-answer-iso.sh" "$W/add" "${3:-$HERE/../profiles/acer.json}"; cp -r "$W/add/." "$W/x/"
genisoimage -udf -allow-limited-size -iso-level 3 -allow-lowercase -relaxed-filenames -J -V CES_X64FREO_EN-US_DV9 \
  -b boot/etfsboot.com -no-emul-boot -boot-load-size 8 -eltorito-alt-boot -b efi/microsoft/boot/efisys.bin -no-emul-boot -o "$OUT" "$W/x"
python3 - "$OUT" <<'PY'
import struct,sys
f=open(sys.argv[1],"r+b"); f.seek(17*2048); d=f.read(2048); assert d[7:30].startswith(b"EL TORITO")
cat=struct.unpack("<I",d[0x47:0x4B])[0]; f.seek(cat*2048+0x40); assert f.read(1) in (b"\x90",b"\x91")
f.seek(cat*2048+0x41); f.write(b"\xef")
PY
rm -rf "$W"; echo "built $OUT"
