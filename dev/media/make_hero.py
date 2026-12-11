#!/usr/bin/env python3
"""Hero images for GitHub / the Omarchy plugin site, drawn with Pillow from the real screenshots.

The site's plugin card shows the image at ~440x175 (object-fit: cover, centred), so the heroes
are 1500x600 (2.5:1) and everything important is large and inside the frame.
Run after capture.py:  python3 -I dev/media/make_hero.py   →  media/hero-1.png … hero-4.png
"""
import os, tomllib
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MEDIA = os.path.join(ROOT, "media")
SHOTS = os.path.join(MEDIA, "screens")
W, H, K = 1500, 600, 2                       # малюємо вдвічі більше, потім зменшуємо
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
LINE = tuple(int(ACC[i] * 0.65 + DARK[i] * 0.35) for i in range(3))

def S(v): return int(round(v * K))
_f = {}
def font(style, size):
    if (style, size) not in _f: _f[(style, size)] = ImageFont.truetype(MONO % style, S(size))
    return _f[(style, size)]

def canvas():
    im = Image.new("RGB", (S(W), S(H)), DARK)
    d = ImageDraw.Draw(im)
    for y in range(S(H)):
        t = y / S(H); d.line([(0, y), (S(W), y)], fill=tuple(int(BG[i] * (1 - t) + DARK[i] * t) for i in range(3)))
    dot = tuple(min(255, c + 10) for c in BG)
    for x in range(0, W, 30):
        for y in range(0, H, 30):
            d.ellipse([S(x) - 2, S(y) - 2, S(x) + 2, S(y) + 2], fill=dot)
    return im

def finish(im, name):
    im.resize((W, H), Image.LANCZOS).save(os.path.join(MEDIA, name)); print("saved", name)

def logo(im, x, y, size):
    """same proportions as the plugin's Logo: square 0.72·size turned 45°, gamepad glyph 0.62·size"""
    d = ImageDraw.Draw(im); cx, cy = S(x + size / 2), S(y + size / 2)
    r = S(size * 0.72) * 2 ** 0.5 / 2
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=ACC)
    d.text((cx, cy), "󰊴", font=ImageFont.truetype(MONO % "Regular", S(size * 0.62)), fill=BG, anchor="mm")

def text(im, xy, s, size, color=FG, style="Bold", anchor="la"):
    ImageDraw.Draw(im).text((S(xy[0]), S(xy[1])), s, font=font(style, size), fill=color, anchor=anchor)

def chip(im, x, y, label, face=None, size=15, h=26):
    d = ImageDraw.Draw(im); f = font("Bold", size)
    w = max(S(h * 1.3), int(d.textlength(label, font=f)) + S(size * 1.1)); hh = S(h)
    box = [S(x), S(y), S(x) + w, S(y) + hh]
    if face: d.rounded_rectangle(box, radius=hh // 2, fill=face)
    else: d.rectangle(box, fill=SEL, outline=ACC, width=K)
    d.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2), label, font=f, fill=BG if face else FG, anchor="mm")
    return w / K

def paste(im, img, x, y, blur=26, off=12, border=True):
    sh = Image.new("RGBA", (img.width + S(90), img.height + S(90)), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rectangle([S(45), S(45), S(45) + img.width, S(45) + img.height], fill=(0, 0, 0, 180))
    sh = sh.filter(ImageFilter.GaussianBlur(S(blur)))
    base = im.convert("RGBA"); base.alpha_composite(sh, (S(x) - S(45) + S(off), S(y) - S(45) + S(off)))
    base.paste(img, (S(x), S(y)))
    if border: ImageDraw.Draw(base).rectangle([S(x), S(y), S(x) + img.width - 1, S(y) + img.height - 1], outline=FG, width=K)
    return base.convert("RGB")

def shot(name, width=None, crop=None, height=None):
    s = Image.open(os.path.join(SHOTS, name)).convert("RGB")
    if crop: s = s.crop(crop)
    if width: return s.resize((S(width), int(S(width) * s.height / s.width)), Image.LANCZOS)
    return s.resize((int(S(height) * s.width / s.height), S(height)), Image.LANCZOS)

def title_block(im, x, y, size=1.0, tagline=True):
    logo(im, x, y, 118 * size)
    text(im, (x + 136 * size, y + 6 * size), "DeskPad", 84 * size)
    if tagline: text(im, (x + 140 * size, y + 100 * size), "Drive Omarchy with a gamepad", 27 * size, MUTED, "Regular")

PAD = (0, 95, 1490, 450)    # зі скріна DeskPad: геймпад з підписами (без заголовка)

# ---------------- 1: назва зліва, великий скрін справа ----------------
im = canvas()
logo(im, 70, 120, 150)
text(im, (70, 300), "DeskPad", 96)
text(im, (74, 412), "Drive Omarchy", 36, FG, "Regular")
text(im, (74, 458), "with a gamepad", 36, FG, "Regular")
im = paste(im, shot("deskpad.png", 900), 590, 52)
finish(im, "hero-1.png")

# ---------------- 2: назва зверху, геймпад зі скріна на всю ширину ----------------
im = canvas()
title_block(im, 70, 36, 0.9)
im = paste(im, shot("deskpad.png", 1360, crop=PAD), 70, 190)
finish(im, "hero-2.png")

# ---------------- 3: назва зліва, скрін геймпада + справжні підказки ----------------
im = canvas()
logo(im, 70, 110, 140)
text(im, (70, 280), "DeskPad", 92)
text(im, (74, 388), "Drive Omarchy", 34, FG, "Regular")
text(im, (74, 432), "with a gamepad", 34, FG, "Regular")
p = shot("deskpad.png", 840, crop=PAD); im = paste(im, p, 610, 90)
y = 90 + p.height / K + 40
h1 = shot("hint-lt.png", 840); im = paste(im, h1, 610, y, 14, 6)
finish(im, "hero-3.png")

# ---------------- 4: намальований геймпад, підписи англійською ----------------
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
        circ(x, y, 13, FACES[n]); d.text(P(x, y + 1), n, font=font("Bold", 12 * k), fill=BG, anchor="mm")
    return P

im = canvas()
k = 1.18; ox, oy = 870 - 210 * k, 200
P = pad(im, ox, oy, k)
d = ImageDraw.Draw(im)
calls = [((110, 12), "LT", None, "Window mode", "L", 180), ((110, 34), "LB", None, "Prev window", "L", 232),
         ((176, 112), "View", None, "Cheatsheet", "L", 284), ((108, 118), "LS", None, "Scroll", "L", 336),
         ((166, 178), "D-pad", None, "Arrows", "L", 388),
         ((310, 12), "RT", None, "Apps", "R", 180), ((310, 34), "RB", None, "Next window", "R", 232),
         ((210, 84), "Xbox", None, "Actions", "R", 284), ((322, 138), "A", FACES["A"], "Click", "R", 336),
         ((268, 182), "RS", None, "Cursor", "R", 388)]
for (bx, by), c, face, label, side, ly in calls:
    tx = ox - 34 if side == "L" else ox + 420 * k + 34
    edge = ox if side == "L" else ox + 420 * k
    d.line([(S(tx), S(ly + 15)), (S(edge), S(ly + 15)), P(bx, by)], fill=LINE, width=K)
    px, py = P(bx, by); d.ellipse([px - S(3.5), py - S(3.5), px + S(3.5), py + S(3.5)], fill=ACC)
    if side == "L":
        cw = max(30 * 1.3, d.textlength(c, font=font("Bold", 17)) / K + 17 * 1.1)
        chip(im, tx - cw, ly, c, face, 17, 30)
        text(im, (tx - cw - 12, ly + 15), label, 21, FG, "Regular", "rm")
    else:
        cw = chip(im, tx, ly, c, face, 17, 30)
        text(im, (tx + cw + 12, ly + 15), label, 21, FG, "Regular", "lm")
logo(im, 60, 36, 84)
text(im, (158, 42), "DeskPad", 52)
text(im, (161, 104), "Drive Omarchy with a gamepad", 20, MUTED, "Regular")
finish(im, "hero-4.png")
