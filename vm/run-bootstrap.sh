#!/bin/bash
# On the test host: restore clean snapshot, boot VM with files.iso, open an elevated cmd via keyboard and start the bootstrap.
# Usage: run-bootstrap.sh [bootstrap args, e.g. -DryRun]
cd ~/easysetup-vm
pkill qemu-system 2>/dev/null; sleep 2; pkill swtpm 2>/dev/null
./restore-clean.sh || exit 1
./make-files-iso.sh
FILES=files.iso ./start-vm.sh || exit 1
python3 wait-desktop.py 900 || exit 1
dark() { echo "screendump $PWD/c.ppm" | nc -U -q1 mon.sock >/dev/null; sleep 1; python3 - <<'PY'
from PIL import Image
im = Image.open("c.ppm").convert("RGB"); w, h = im.size
p = im.getpixel((int(w*.45), int(h*.4)))
raise SystemExit(0 if max(p) < 40 else 1)   # dark console area = cmd window is open
PY
}
for try in 1 2 3 4; do
  sleep 30
  python3 typer.py key meta_l-r; sleep 6
  python3 typer.py text cmd; sleep 2
  python3 typer.py key ctrl-shift-ret; sleep 20   # UAC secure desktop
  python3 typer.py key alt-y; sleep 15
  dark && break
  echo "cmd window not open (try $try), retrying"; python3 typer.py key esc
done
dark || { echo "could not open cmd"; exit 1; }
python3 typer.py text "D:\\bootstrap\\bootstrap.bat $*"; sleep 1
python3 typer.py key ret
echo started
