"""Tiny adb UI driver used only to capture screenshots of the running app.
usage: ui.py tap "text"      (substring of text/content-desc; first match, optional :n for nth)
       ui.py list            (print visible labels)
       ui.py shot out.png
       ui.py swipe x1 y1 x2 y2 [ms]
       ui.py type "text"
"""
import re, subprocess, sys, time, os
sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ADB = r"C:\Developement\andriodsdk\platform-tools\adb.exe"
def adb(*a, out=False):
    r = subprocess.run([ADB, *a], capture_output=True)
    return r.stdout if out else None
def nodes():
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    xml = adb("exec-out", "cat", "/sdcard/ui.xml", out=True).decode("utf8", "ignore")
    res = []
    for m in re.finditer(r'<node [^>]*?text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
        t, d, x1, y1, x2, y2 = m.groups()
        label = (t or d).replace("&#10;", " / ")
        if label.strip():
            res.append((label, int(x1), int(y1), int(x2), int(y2)))
    return res
cmd = sys.argv[1]
if cmd == "list":
    for l, x1, y1, x2, y2 in nodes():
        print(f"{l[:70]!r:75} {(x1+x2)//2},{(y1+y2)//2}")
elif cmd == "tap":
    want = sys.argv[2]; nth = 0
    if ":" in want and want.rsplit(":", 1)[1].isdigit():
        want, nth = want.rsplit(":", 1); nth = int(nth)
    hits = [n for n in nodes() if want.lower() in n[0].lower()]
    if len(hits) <= nth:
        print("NOT FOUND", want); sys.exit(1)
    l, x1, y1, x2, y2 = hits[nth]
    adb("shell", "input", "tap", str((x1+x2)//2), str((y1+y2)//2)); print("tapped", l[:60])
elif cmd == "xy":
    adb("shell", "input", "tap", sys.argv[2], sys.argv[3])
elif cmd == "shot":
    data = adb("exec-out", "screencap", "-p", out=True)
    open(sys.argv[2], "wb").write(data); print("saved", sys.argv[2], len(data))
elif cmd == "swipe":
    adb("shell", "input", "swipe", *sys.argv[2:6], sys.argv[6] if len(sys.argv) > 6 else "400")
elif cmd == "type":
    adb("shell", "input", "text", sys.argv[2].replace(" ", "%s"))
elif cmd == "back":
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
