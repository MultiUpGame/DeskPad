#!/usr/bin/env python3
"""Real screenshots of DeskPad for README / store page.

Opens DeskPad, clicks through it with a virtual mouse/keyboard (python-evdev uinput),
takes grim screenshots and crops each to the DeskPad card by its border.
Output: media/screens/*.png   Run: python3 -I dev/media/capture.py
"""
import json, os, subprocess, sys, time
from PIL import Image
from evdev import UInput, ecodes as e

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "media", "screens")
TMP = "/tmp/deskpad-capture.png"
os.makedirs(OUT, exist_ok=True)

if "HYPRLAND_INSTANCE_SIGNATURE" not in os.environ:
    d = "/run/user/%d/hypr" % os.getuid()
    os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = sorted(os.listdir(d), key=lambda n: os.path.getmtime(os.path.join(d, n)))[-1]

ui = UInput({e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT], e.EV_REL: [e.REL_X, e.REL_Y]}, name="deskpad-capture-mouse")
kb = UInput({e.EV_KEY: [e.KEY_ESC, e.KEY_DOWN, e.KEY_UP, e.KEY_LEFT, e.KEY_RIGHT, e.KEY_ENTER]}, name="deskpad-capture-kbd")
time.sleep(0.6)

def sh(*a): return subprocess.run(a, capture_output=True, text=True).stdout
def cursor(): return json.loads(sh("hyprctl", "cursorpos", "-j"))
def goto(x, y):
    for _ in range(8):
        p = cursor(); dx, dy = x - p["x"], y - p["y"]
        if abs(dx) < 2 and abs(dy) < 2: return
        ui.write(e.EV_REL, e.REL_X, int(dx)); ui.write(e.EV_REL, e.REL_Y, int(dy)); ui.syn(); time.sleep(0.08)
def click(x, y, wait=0.8):
    goto(x, y); time.sleep(0.15)
    ui.write(e.EV_KEY, e.BTN_LEFT, 1); ui.syn(); time.sleep(0.05)
    ui.write(e.EV_KEY, e.BTN_LEFT, 0); ui.syn(); time.sleep(wait)
def key(k, wait=0.3):
    kb.write(e.EV_KEY, k, 1); kb.syn(); time.sleep(0.04); kb.write(e.EV_KEY, k, 0); kb.syn(); time.sleep(wait)
def park(): goto(1910, 1070)   # курсор у кут, щоб не було hover-підсвітки

def grab():
    subprocess.run(["grim", TMP], check=True)
    return Image.open(TMP).convert("RGB")

def card_box(im, y_scan=None, x_scan=None, y_min=40):
    """outer box of a bordered card: from the screen edges inward, the first border pixel
    that has the card background 3 px further inside"""
    W, H = im.size
    y_scan = y_scan if y_scan is not None else H // 2
    x_scan = x_scan if x_scan is not None else W // 2
    def near(p, q): return sum(abs(a - b) for a, b in zip(p, q)) < 24
    def edge(x, y, dx, dy): return near(im.getpixel((x, y)), BORDER) and near(im.getpixel((x + 3 * dx, y + 3 * dy)), BG)
    l = next(x for x in range(W - 3) if edge(x, y_scan, 1, 0))
    r = next(x for x in range(W - 1, 3, -1) if edge(x, y_scan, -1, 0))
    t = next(y for y in range(y_min, H - 3) if edge(x_scan, y, 0, 1))
    b = next(y for y in range(H - 1, 3, -1) if edge(x_scan, y, 0, -1))
    return (l, t, r + 1, b + 1)

BORDER, BG = (194, 194, 176), (34, 34, 34)   # рамка й фон меню в поточній темі
try:
    import tomllib
    th = tomllib.load(open(os.path.expanduser("~/.local/state/omarchy/current/theme/colors.toml"), "rb"))
    hexc = lambda v: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5))
    BORDER, BG = hexc(th["foreground"]), hexc(th["background"])
except Exception:
    pass

def card_edge_h(im, x, y):
    near = lambda p, q: sum(abs(a - b) for a, b in zip(p, q)) < 24
    return near(im.getpixel((x, y)), BORDER) and near(im.getpixel((x, y + 3)), BG) and not near(im.getpixel((x, y - 3)), BG)

def save(im, box, name):
    im.crop(box).save(os.path.join(OUT, name)); print("saved", name, box)

def toggle(): subprocess.run(["omarchy-shell", "deskpad", "toggle"])

# 1. звичайний вигляд
park(); toggle(); time.sleep(1.5)
im = grab(); box = card_box(im); save(im, box, "deskpad.png")
# 2. режим редагування (кнопка «Редагувати» — праворуч угорі картки)
click(box[2] - 110, box[1] + 62, 1.2); park(); time.sleep(0.6)
im = grab(); ebox = card_box(im); save(im, ebox, "editing.png")
# 3. вибір дії: клік на рядок «Стрілка вгору» (ліва колонка, 7-й рядок)
click(ebox[0] + 470, ebox[1] + 323, 1.0); key(e.KEY_LEFT); key(e.KEY_DOWN); key(e.KEY_DOWN); key(e.KEY_RIGHT); key(e.KEY_DOWN)
park(); time.sleep(0.4)
im = grab(); save(im, card_box(im), "picker.png")
key(e.KEY_ESC); key(e.KEY_ESC, 0.8)

# 4. підказки внизу екрана
for mode in ("lt", "xbox"):
    subprocess.run(["omarchy-shell", "deskpad", "hint", mode]); time.sleep(0.6)
    im = grab(); W, H = im.size
    # картка підказки внизу по центру: верхня рамка — шукаємо знизу вгору в нижній смузі
    t = next(y for y in range(H - 1, H - 300, -1) if card_edge_h(im, W // 2, y))
    box = card_box(im, y_scan=t + 20, x_scan=W // 2, y_min=t - 2)
    save(im, box, f"hint-{mode}.png")
    subprocess.run(["omarchy-shell", "deskpad", "hint", "none"]); time.sleep(0.3)

ui.close(); kb.close()
