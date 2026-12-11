#!/usr/bin/env python3
"""Hero images for GitHub / the Omarchy plugin site, drawn with Pillow from the real screenshots.

1280x640 (2:1); the plugin site's card shows its middle (~440x175, object-fit: cover).
Run after capture.py:  python3 -I dev/media/make_hero.py   →  media/hero.png
"""
import os, tomllib
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MEDIA = os.path.join(ROOT, "media")
SHOTS = os.path.join(MEDIA, "screens")
W, H, K = 1280, 640, 2                       # малюємо вдвічі більше, потім зменшуємо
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
    """як Logo у плагіні: квадрат 0.72·size під 45°, геймпад-гліф по центру (ширина гліфа = 0.52 ширини ромба, як на скріні)"""
    d = ImageDraw.Draw(im); cx, cy = S(x + size / 2), S(y + size / 2)
    r = S(size * 0.72) * 2 ** 0.5 / 2
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=ACC)
    f = ImageFont.truetype(MONO % "Regular", S(size * 0.62))
    l, t, rr, b = f.getbbox("󰊴")
    f = ImageFont.truetype(MONO % "Regular", int(S(size * 0.62) * (0.52 * 2 * r) / (rr - l)))
    l, t, rr, b = f.getbbox("󰊴")
    d.text((cx - (l + rr) / 2, cy - (t + b) / 2), "󰊴", font=f, fill=BG)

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

# ---------------- головна картинка ----------------
# 1280x640 (2:1). На сайті плагінів картка показує середину ~2.5:1 — усе важливе тримаємо
# в середніх ~80% висоти.
im = canvas()
logo(im, 56, 150, 150)
text(im, (56, 318), "DeskPad", 84)
text(im, (60, 420), "Drive Omarchy", 31, FG, "Regular")
text(im, (60, 462), "with a gamepad", 31, FG, "Regular")
shot_img = shot("deskpad.png", 800)
im = paste(im, shot_img, 440, (H - shot_img.height / K) / 2)
finish(im, "hero.png")
