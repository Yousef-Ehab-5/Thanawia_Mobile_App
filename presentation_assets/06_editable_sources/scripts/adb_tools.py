"""Tiny adb helper used to capture the real running app (no app code is touched).

Usage (examples):
  python adb_tools.py shot 05_home            -> raw_screenshots/05_home.png
  python adb_tools.py tap "Sign in"           -> taps the element whose text / description matches
  python adb_tools.py tapxy 540 1200
  python adb_tools.py type "text"
  python adb_tools.py swipe up|down
  python adb_tools.py texts                   -> prints visible texts (accessibility tree)
  python adb_tools.py back

The device serial comes from ANDROID_SERIAL (default emulator-5554).
"""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ADB = os.environ.get("ADB", r"C:\Developement\andriodsdk\platform-tools\adb.exe")
SERIAL = os.environ.get("ANDROID_SERIAL", "emulator-5554")
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get(
    "SHOT_DIR",
    os.path.normpath(os.path.join(HERE, "..", "..", "03_mobile_experience", "raw_screenshots")),
)


def adb(*args, binary=False):
    r = subprocess.run([ADB, "-s", SERIAL, *args], capture_output=True)
    return r.stdout if binary else r.stdout.decode("utf-8", "replace")


def shot(name):
    os.makedirs(OUT, exist_ok=True)
    data = adb("exec-out", "screencap", "-p", binary=True)
    path = os.path.join(OUT, name + ".png")
    with open(path, "wb") as f:
        f.write(data)
    print(path, len(data))


def dump():
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    xml = adb("exec-out", "cat", "/sdcard/ui.xml")
    return ET.fromstring(xml[xml.index("<"):])


def nodes():
    out = []
    for n in dump().iter("node"):
        text = (n.get("text") or "").strip()
        desc = (n.get("content-desc") or "").strip()
        b = re.findall(r"\d+", n.get("bounds") or "")
        if len(b) == 4 and (text or desc):
            x1, y1, x2, y2 = map(int, b)
            out.append((text or desc, (x1 + x2) // 2, (y1 + y2) // 2, (x1, y1, x2, y2),
                        n.get("clickable") == "true"))
    return out


def tapxy(x, y):
    adb("shell", "input", "tap", str(x), str(y))


def tap(label, nth=0, exact=False):
    hits = [n for n in nodes()
            if (n[0] == label if exact else label.lower() in n[0].lower())]
    if len(hits) <= nth:
        print("NOT FOUND:", label)
        return False
    _, x, y, _, _ = hits[nth]
    tapxy(x, y)
    print("tapped", label, x, y)
    return True


def wait_for(label, secs=40):
    end = time.time() + secs
    while time.time() < end:
        try:
            if any(label.lower() in n[0].lower() for n in nodes()):
                print("found", label)
                return True
        except Exception:
            pass
        time.sleep(1.5)
    print("TIMEOUT waiting for", label)
    return False


def type_text(t):
    adb("shell", "input", "text", t.replace(" ", "%s"))


def swipe(direction="up", dist=900):
    x = 540
    y1, y2 = (1700, 1700 - dist) if direction == "up" else (700, 700 + dist)
    adb("shell", "input", "swipe", str(x), str(y1), str(x), str(y2), "350")


def main(argv):
    cmd = argv[1]
    if cmd == "shot":
        shot(argv[2])
    elif cmd == "tap":
        tap(argv[2], int(argv[3]) if len(argv) > 3 else 0)
    elif cmd == "tapx":
        tap(argv[2], int(argv[3]) if len(argv) > 3 else 0, exact=True)
    elif cmd == "tapxy":
        tapxy(argv[2], argv[3])
    elif cmd == "wait":
        wait_for(argv[2], int(argv[3]) if len(argv) > 3 else 40)
    elif cmd == "type":
        type_text(argv[2])
    elif cmd == "swipe":
        swipe(argv[2])
    elif cmd == "back":
        adb("shell", "input", "keyevent", "4")
    elif cmd == "texts":
        for t, x, y, b, c in nodes():
            print(f"{x:5d},{y:5d} {'*' if c else ' '} {t[:90]!r}")
    else:
        print(__doc__)


if __name__ == "__main__":
    main(sys.argv)
