#!/usr/bin/env python3
"""Hero images (1280x640) for GitHub / Omarchy plugin page, drawn with Pillow from the real screenshots.
Run after capture.py:  python3 -I dev/media/make_hero.py   →  media/hero-A.png, hero-B.png, hero-C.png
"""
import os, tomllib
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MEDIA = os.path.join(ROOT, "media")
SHOTS = os.path.join(MEDIA, "screens")
W, H, K = 1280, 640, 2                      # малюємо вдвічі більше, потім зменшуємо (згладжування)
MONO = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-%s.ttf"

def hexc(v): return tuple(int(v[i:i + 2], 16) for i in (1, 3, 5))
try:
    T = {k: hexc(v) for k, v in tomllib.load(open(os.path.expanduser("~/.local/state/omarchy/current/theme/colors.toml"), "rb")).items()
         if isinstance(v, str) and v.startswith("#")}
except Exception:
    T = {}
ACC = T.get("accent", (120, 130, 75)); BG = T.get("background", (34, 34, 34)); DARK = T.get("darker_background", (18, 18, 18))
FG = T.get("foreground", (194, 194, 176)); MUTED = T.get("light_foreground", (138, 138, 126)); SEL = T.get("selection", (56, 56, 56))
FACES = {"A": T.get("green", (95, 135, 95)), "B": T.get("red", (104, 87, 66)), "X": T.get("blue", (120, 130, 75)), "Y": T.get("yellow", (179, 109, 67))}

def S(v): return int(round(v * K))
_f = {}
def font(style, size):
    key = (style, size)
    if key not in _f: _f[key] = ImageFont.truetype(MONO % style, S(size))
    return _f[key]

def canvas():
    im = Image.new("RGB", (S(W), S(H)), DARK)
    d = ImageDraw.Draw(im)
    for y in range(S(H)):                       # вертикальний градієнт
        t = y / S(H); c = tuple(int(BG[i] * (1 - t) + DARK[i] * t) for i in range(3))
        d.line([(0, y), (S(W), y)], fill=c)
    for x in range(0, W, 32):                   # ледь помітна сітка крапок
        for y in range(0, H, 32):
            d.ellipse([S(x) - 2, S(y) - 2, S(x) + 2, S(y) + 2], fill=tuple(min(255, c + 10) for c in BG))
    return im

def finish(im, name):
    im.resize((W, H), Image.LANCZOS).save(os.path.join(MEDIA, name)); print("saved", name)

def logo(im, x, y, size):
    d = ImageDraw.Draw(im); c = (S(x + size / 2), S(y + size / 2)); r = S(size / 2)
    d.polygon([(c[0], c[1] - r), (c[0] + r, c[1]), (c[0], c[1] + r), (c[0] - r, c[1])], fill=ACC)
    f = ImageFont.truetype(MONO % "Bold", int(r * 0.88))
    d.text(c, "󰊴", font=f, fill=BG, anchor="mm")

def text(im, xy, s, size, color=FG, style="Bold", anchor="la"):
    ImageDraw.Draw(im).text((S(xy[0]), S(xy[1])), s, font=font(style, size), fill=color, anchor=anchor)

def chip(im, x, y, label, face=None, size=15):
    d = ImageDraw.Draw(im); f = font("Bold", size)
    w = max(S(34), int(d.textlength(label, font=f)) + S(16)); h = S(26)
    box = [S(x), S(y), S(x) + w, S(y) + h]
    if face: d.rounded_rectangle(box, radius=h // 2, fill=face)
    else: d.rectangle(box, fill=SEL, outline=ACC, width=K)
    d.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2), label, font=f, fill=BG if face else FG, anchor="mm")
    return w / K

def shadow_paste(im, shot, x, y, blur=28, off=14):
    sh = Image.new("RGBA", (shot.width + S(80), shot.height + S(80)), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rectangle([S(40), S(40), S(40) + shot.width, S(40) + shot.height], fill=(0, 0, 0, 170))
    sh = sh.filter(ImageFilter.GaussianBlur(S(blur)))
    base = im.convert("RGBA"); base.alpha_composite(sh, (S(x) - S(40) + S(off), S(y) - S(40) + S(off)))
    base.paste(shot, (S(x), S(y))); return base.convert("RGB")

def shot(name, width):
    s = Image.open(os.path.join(SHOTS, name)).convert("RGB")
    return s.resize((S(width), int(S(width) * s.height / s.width)), Image.LANCZOS)

# ---------------- A: назва зліва, справжній скрін справа ----------------
im = canvas()
logo(im, 64, 150, 92)
text(im, (64, 268), "DeskPad", 64)
text(im, (66, 350), "Drive Omarchy with a gamepad", 24, MUTED, "Regular")
x = 66
for lbl in ("cursor", "windows", "workspaces", "cheatsheet"):
    x += chip(im, x, 400, lbl, size=14) + 10
text(im, (66, 470), "makima · Hyprland · Omarchy shell plugin", 16, MUTED, "Regular")
im = shadow_paste(im, shot("deskpad.png", 760), 560, 110)
finish(im, "hero-A.png")

# ---------------- B: великий геймпад із підписами ----------------
def bez(p0, p1, p2, p3, n=24):
    return [tuple((1 - t) ** 3 * p0[i] + 3 * (1 - t) ** 2 * t * p1[i] + 3 * (1 - t) * t * t * p2[i] + t ** 3 * p3[i] for i in (0, 1))
            for t in (j / n for j in range(n + 1))]
def pad(im, ox, oy, k):
    d = ImageDraw.Draw(im)
    P = lambda x, y: (S(ox + x * k), S(oy + y * k))
    pts = [(115, 44), (305, 44)] + bez((305, 44), (370, 44), (398, 78), (408, 140)) + bez((408, 140), (420, 225), (414, 285), (372, 290)) \
        + bez((372, 290), (342, 293), (322, 255), (298, 222)) + [(122, 222)] + bez((122, 222), (98, 255), (78, 293), (48, 290)) \
        + bez((48, 290), (6, 285), (0, 225), (12, 140)) + bez((12, 140), (22, 78), (50, 44), (115, 44))
    for r in ((62, 26, 158, 42), (262, 26, 358, 42)):
        d.rectangle([*P(r[0], r[1]), *P(r[2], r[3])], fill=BG, outline=ACC, width=K)
    d.polygon([P(*p) for p in pts], fill=SEL, outline=ACC, width=S(2))
    def circ(x, y, r, fill, outline=None):
        d.ellipse([*P(x - r, y - r), *P(x + r, y + r)], fill=fill, outline=outline, width=K * 2)
    circ(108, 118, 28, BG, ACC); circ(108, 118, 16, SEL); circ(268, 182, 28, BG, ACC); circ(268, 182, 16, SEL)
    d.rectangle([*P(143, 170), *P(189, 186)], fill=BG); d.rectangle([*P(158, 155), *P(174, 201)], fill=BG)
    circ(176, 112, 9, BG, ACC); circ(244, 112, 9, BG, ACC); circ(210, 84, 16, ACC); circ(210, 132, 6, BG, ACC)
    for n, x, y in (("Y", 322, 86), ("X", 296, 112), ("B", 348, 112), ("A", 322, 138)):
        circ(x, y, 13, FACES[n]); d.text(P(x, y), n, font=font("Bold", 13 * k), fill=BG, anchor="mm")
    return P

im = canvas()
k = 1.25; ox, oy = (W - 420 * k) / 2, 150
P = pad(im, ox, oy, k)
d = ImageDraw.Draw(im)
calls = [  # (кнопка на малюнку, чип, колір, підпис, бік, y підпису)
    ((110, 12), "LT", None, "Window mode", "L", 150), ((110, 34), "LB", None, "Previous window", "L", 200),
    ((108, 118), "LS", None, "Scroll", "L", 300), ((166, 178), "D-pad", None, "Arrow keys", "L", 400), ((176, 112), "View", None, "Cheatsheet", "L", 250),
    ((310, 12), "RT", None, "App launcher", "R", 150), ((310, 34), "RB", None, "Next window", "R", 200), ((210, 84), "Xbox", None, "Actions layer", "R", 250),
    ((322, 138), "A", FACES["A"], "Left click", "R", 300), ((348, 112), "B", FACES["B"], "Right click", "R", 350), ((268, 182), "RS", None, "Cursor", "R", 400),
]
for (bx, by), c, face, label, side, ly in calls:
    tx = ox - 40 if side == "L" else ox + 420 * k + 40
    edge = ox if side == "L" else ox + 420 * k
    d.line([(S(tx), S(ly + 13)), (S(edge), S(ly + 13)), P(bx, by)], fill=tuple(int(ACC[i] * 0.65 + DARK[i] * 0.35) for i in range(3)), width=K)
    d.ellipse([P(bx, by)[0] - S(3), P(bx, by)[1] - S(3), P(bx, by)[0] + S(3), P(bx, by)[1] + S(3)], fill=ACC)
    fl = font("Regular", 17)
    if side == "L":
        cw = max(34, (d.textlength(c, font=font("Bold", 15)) / K) + 16)
        chip(im, tx - cw, ly, c, face)
        text(im, (tx - cw - 12, ly + 13), label, 17, FG, "Regular", "rm")
    else:
        cw = chip(im, tx, ly, c, face)
        text(im, (tx + cw + 12, ly + 13), label, 17, FG, "Regular", "lm")
logo(im, 64, 40, 54)
text(im, (134, 47), "DeskPad", 34)
text(im, (136, 90), "Gamepad desktop control for Omarchy", 16, MUTED, "Regular")
text(im, (W / 2, 590), "hold LT — move · resize · close windows      hold Xbox — workspaces · tabs · volume", 16, MUTED, "Regular", "mm")
finish(im, "hero-B.png")

# ---------------- C: скрін на весь кадр, підказка внизу ----------------
bgshot = Image.open(os.path.join(SHOTS, "deskpad.png")).convert("RGB").resize((S(W), S(H)), Image.LANCZOS)
im = Image.blend(bgshot.filter(ImageFilter.GaussianBlur(S(14))), Image.new("RGB", bgshot.size, DARK), 0.55)
s = shot("deskpad.png", 900)
s = s.crop((0, 0, s.width, min(s.height, S(420))))
im = shadow_paste(im, s, (W - 900) / 2, 150)
logo(im, (W - 470) / 2, 36, 70)
text(im, ((W - 470) / 2 + 92, 44), "DeskPad", 46)
text(im, ((W - 470) / 2 + 94, 100), "your gamepad drives Omarchy", 18, MUTED, "Regular")
h = Image.open(os.path.join(SHOTS, "hint-lt.png")).convert("RGB")
h = h.resize((S(820), int(S(820) * h.height / h.width)), Image.LANCZOS)
im = shadow_paste(im, h, (W - 820) / 2, 588 - h.height / K, 16, 6)
finish(im, "hero-C.png")
