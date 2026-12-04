#!/usr/bin/env python3
"""Type text / key combos into the QEMU VM via the HMP monitor socket. Usage: typer.py text 'cmd' | key 'ctrl-shift-ret' | ..."""
import socket, sys, time, os
SOCK = os.path.join(os.environ.get('VMDIR', os.path.expanduser('~/easysetup-vm')), 'mon.sock')
SPECIAL = {' ':'spc','\\':'backslash','.':'dot','-':'minus','/':'slash',',':'comma',':':'shift-semicolon',';':'semicolon','_':'shift-minus','=':'equal','"':'shift-apostrophe',"'":'apostrophe','(':'shift-9',')':'shift-0','|':'shift-backslash','>':'shift-dot','<':'shift-comma','&':'shift-7','*':'shift-8','$':'shift-4','%':'shift-5','~':'shift-grave_accent','`':'grave_accent','[':'bracket_left',']':'bracket_right','!':'shift-1','@':'shift-2','#':'shift-3','+':'shift-equal'}
def mon(cmds):
    s = socket.socket(socket.AF_UNIX); s.connect(SOCK); s.settimeout(1)
    try: s.recv(4096)
    except Exception: pass
    for c in cmds:
        s.send((c + '\n').encode()); time.sleep(0.06)
        try: s.recv(4096)
        except Exception: pass
    s.close()
def keys(text):
    out = []
    for ch in text:
        if ch.isalpha() and ch.isupper(): out.append('shift-' + ch.lower())
        elif ch.isalnum(): out.append(ch)
        else: out.append(SPECIAL[ch])
    return ['sendkey ' + k for k in out]
if __name__ == '__main__':
    mode, arg = sys.argv[1], sys.argv[2]
    mon(keys(arg) if mode == 'text' else ['sendkey ' + arg])
