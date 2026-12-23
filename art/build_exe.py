"""Baut build/MoneyInc/MoneyInc.exe: python art/build_exe.py
Nimmt die installierte Godot-Version als Programm, packt das Spiel daneben und setzt das eigene Icon ein.
So ist keine zusätzliche Exportvorlage nötig."""
import ctypes, os, shutil, struct, subprocess, sys
from ctypes import wintypes as wt
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT") or open(os.path.join(ROOT, "art", "godot_pfad.txt"), encoding="utf-8").read().strip()  # Pfad zur Godot-Konsolenversion
EDITOR = GODOT.removesuffix("_console.exe")
OUT = os.path.join(ROOT, "build", "MoneyInc")
EXE = os.path.join(OUT, "MoneyInc.exe")
os.makedirs(OUT, exist_ok=True)
open(os.path.join(ROOT, "build", ".gdignore"), "w").close()
r = subprocess.run([EDITOR + "_console.exe", "--headless", "--path", ROOT, "--export-pack", "Windows", os.path.join(OUT, "MoneyInc.pck")], capture_output=True, text=True, encoding="utf-8", errors="replace")
if not os.path.exists(os.path.join(OUT, "MoneyInc.pck")) or "SCRIPT ERROR" in r.stdout + r.stderr:
    sys.exit(r.stdout[-2000:] + r.stderr[-2000:])
shutil.copyfile(EDITOR + ".exe", EXE)

k = ctypes.WinDLL("kernel32", use_last_error=True)
P = ctypes.c_void_p
k.LoadLibraryExW.restype = P
k.LoadLibraryExW.argtypes = [wt.LPCWSTR, P, wt.DWORD]
k.FreeLibrary.argtypes = [P]
CB = ctypes.WINFUNCTYPE(wt.BOOL, P, P, P, P)
CBL = ctypes.WINFUNCTYPE(wt.BOOL, P, P, P, wt.WORD, P)
k.EnumResourceNamesW.argtypes = [P, P, CB, P]
k.EnumResourceLanguagesW.argtypes = [P, P, P, CBL, P]
k.BeginUpdateResourceW.restype = P
k.BeginUpdateResourceW.argtypes = [wt.LPCWSTR, wt.BOOL]
k.UpdateResourceW.argtypes = [P, P, P, wt.WORD, P, wt.DWORD]
k.EndUpdateResourceW.argtypes = [P, wt.BOOL]
RT_ICON, RT_GROUP = 3, 14
groups = []
mod = k.LoadLibraryExW(EXE, None, 2)
def name_of(n):
    return n if (n or 0) < 65536 else ctypes.wstring_at(n)
def on_lang(m, t, n, lang, p):
    groups.append((name_of(n), lang))
    return True
def on_name(m, t, n, p):
    k.EnumResourceLanguagesW(m, t, n, cb_lang, None)
    return True
cb_lang, cb_name = CBL(on_lang), CB(on_name)
k.EnumResourceNamesW(mod, RT_GROUP, cb_name, None)
k.FreeLibrary(mod)
ico = open(os.path.join(ROOT, "icon.ico"), "rb").read()
count = struct.unpack_from("<H", ico, 4)[0]
h = k.BeginUpdateResourceW(EXE, False)
group = struct.pack("<HHH", 0, 1, count)
langs = {l for _, l in groups} or {1033}
for i in range(count):
    w, hh, c, res, planes, bits, size, off = struct.unpack_from("<BBBBHHII", ico, 6 + 16 * i)
    data = ico[off:off + size]
    for l in langs:
        assert k.UpdateResourceW(h, RT_ICON, 900 + i, l, data, size), ctypes.get_last_error()
    group += struct.pack("<BBBBHHIH", w, hh, c, res, planes, bits, size, 900 + i)
for n, l in groups or [(1, 1033)]:
    buf = ctypes.create_unicode_buffer(n) if isinstance(n, str) else None
    assert k.UpdateResourceW(h, RT_GROUP, ctypes.cast(buf, P) if buf else n, l, group, len(group)), ctypes.get_last_error()
assert k.EndUpdateResourceW(h, False), ctypes.get_last_error()
print("FERTIG", groups, os.path.getsize(EXE) // 1048576, "MB +", os.path.getsize(os.path.join(OUT, "MoneyInc.pck")) // 1048576, "MB")
