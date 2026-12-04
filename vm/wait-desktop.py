#!/usr/bin/env python3
"""Wait until the Windows taskbar is drawn (light pixel strip at the bottom centre). Run on the test host."""
import subprocess, time, os, sys
from PIL import Image
D = os.environ.get('VMDIR', os.path.expanduser('~/easysetup-vm'))
deadline = time.time() + int(sys.argv[1] if len(sys.argv) > 1 else 600)
while time.time() < deadline:
    subprocess.run(f'echo "screendump {D}/w.ppm" | nc -U -q1 {D}/mon.sock >/dev/null', shell=True)
    time.sleep(1)
    try:
        im = Image.open(f'{D}/w.ppm').convert('RGB'); w, h = im.size
        px = [im.getpixel((int(w*x), h-12)) for x in (0.25, 0.4, 0.6, 0.75)]
        if all(min(p) > 225 and max(p)-min(p) < 20 for p in px):
            time.sleep(25); print('desktop ready'); sys.exit(0)   # let the shell settle
    except Exception: pass
    time.sleep(5)
print('timeout'); sys.exit(1)
