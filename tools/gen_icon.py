"""Generate the Grahavani app icon and logo artwork into assets/branding/.

Concept: the North Indian Kundli chart (a square with its two diagonals and the
inner diamond) in gold, inside a ring of twelve zodiac markers, on a midnight
indigo sky. Colours are the app theme's (lib/core/theme/app_theme.dart).

Usage: python tools/gen_icon.py assets/branding
Needs: pillow, numpy.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)

S = 2048  # working size; images are downscaled for output (anti-aliasing)

NIGHT = (7, 11, 31)
NIGHT_MID = (21, 17, 58)
NIGHT_PURPLE = (43, 22, 72)
GOLD_LIGHT = (247, 220, 154)
GOLD = (232, 183, 84)
GOLD_DEEP = (168, 116, 26)
IVORY = (243, 238, 221)


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sky(w, h, glow_center=(0.5, 0.36)):
    """Deep indigo radial gradient, lighter purple behind the emblem."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = glow_center[0] * w, glow_center[1] * h
    d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / (0.78 * max(w, h))
    d = np.clip(d, 0, 1)[..., None]
    c0, c1, c2 = (np.array(c, np.float32) for c in (NIGHT_PURPLE, NIGHT_MID, NIGHT))
    mid = np.clip(d / 0.55, 0, 1)
    outer = np.clip((d - 0.55) / 0.45, 0, 1)
    img = np.where(d < 0.55, c0 + (c1 - c0) * mid, c1 + (c2 - c1) * outer)
    return Image.fromarray(img.astype(np.uint8), "RGB").convert("RGBA")


def gold_gradient(w, h, top=GOLD_LIGHT, mid=GOLD, bottom=GOLD_DEEP):
    t = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    a, b, c = (np.array(x, np.float32) for x in (top, mid, bottom))
    col = np.where(t < 0.5, a + (b - a) * (t / 0.5), b + (c - b) * ((t - 0.5) / 0.5))
    col = np.broadcast_to(col, (h, w, 3))
    return Image.fromarray(col.astype(np.uint8), "RGB").convert("RGBA")


def stars(img, seed=11, count=70, keep_out=0.0, max_alpha=230, exclude=()):
    """Scatter faint stars; none inside the circle of radius keep_out*S/2."""
    rnd = random.Random(seed)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = img.size
    placed = 0
    while placed < count:
        x, y = rnd.uniform(0.03, 0.97) * w, rnd.uniform(0.03, 0.97) * h
        if math.hypot(x - w / 2, y - h / 2) < keep_out * w / 2:
            continue
        if any((k[0] == 'circle' and math.hypot(x - k[1], y - k[2]) < k[3]) or
               (k[0] == 'rect' and k[1] < x < k[3] and k[2] < y < k[4]) for k in exclude):
            continue
        r = rnd.choice([1.4, 1.8, 2.4, 3.2, 4.4]) * w / 2048 * 1.6
        a = rnd.randint(90, max_alpha)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(*IVORY, a))
        if r > 5 * w / 2048 and rnd.random() < 0.5:  # little sparkle
            L = r * 3.2
            d.line([x - L, y, x + L, y], fill=(*IVORY, a // 2), width=max(1, int(r / 3)))
            d.line([x, y - L, x, y + L], fill=(*IVORY, a // 2), width=max(1, int(r / 3)))
        placed += 1
    return Image.alpha_composite(img, layer)


def glow(mask, radius, color, strength=1.0):
    g = mask.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: int(v * strength))
    layer = Image.new("RGBA", mask.size, (*color, 0))
    layer.putalpha(g)
    return layer


def emblem(size, scale=1.0, mono=False, cx=0.5, cy=0.5, band=True):
    """The chart emblem as an RGBA layer of [size]x[size]. [scale] shrinks it
    about the centre (used for the adaptive icon's safe zone)."""
    w = size
    unit = w * scale  # emblem is designed on a 'unit' sized square
    ox, oy = w * cx - unit / 2, w * cy - unit / 2

    def P(x, y):  # design coordinates 0..1 -> pixels
        return (ox + x * unit, oy + y * unit)

    line_mask = Image.new("L", (w, w), 0)
    fill_mask = Image.new("L", (w, w), 0)
    dot_mask = Image.new("L", (w, w), 0)
    ld, fd, dd = (ImageDraw.Draw(m) for m in (line_mask, fill_mask, dot_mask))

    # Zodiac band: two thin rings with 12 diamond markers between them.
    # The markers are offset by 15 degrees so the ring never reads as a clock.
    cxp, cyp = P(0.5, 0.5)
    R_out, R_in = 0.465 * unit, 0.395 * unit
    rings = ((R_out, 0.0115), (R_in, 0.0065)) if band else ((R_in, 0.011),)
    for R, wd in rings:
        ld.ellipse([cxp - R, cyp - R, cxp + R, cyp + R], outline=255, width=max(2, round(wd * unit)))
    R_mid = (R_out + R_in) / 2
    half_len, half_wid = 0.026 * unit, 0.0135 * unit
    for k in range(12 if band else 0):
        a = math.radians(30 * k + 15 - 90)
        ux, uy = math.cos(a), math.sin(a)  # radial direction
        vx, vy = -uy, ux  # tangential direction
        x, y = cxp + R_mid * ux, cyp + R_mid * uy
        dd.polygon([
            (x + half_len * ux, y + half_len * uy),
            (x + half_wid * vx, y + half_wid * vy),
            (x - half_len * ux, y - half_len * uy),
            (x - half_wid * vx, y - half_wid * vy),
        ], fill=255)

    # The chart: square, diagonals, inner diamond.
    q0, q1 = 0.5 - 0.245, 0.5 + 0.245
    lw = max(2, round(0.0175 * unit))
    thin = max(2, round(0.0125 * unit))
    ld.rectangle([*P(q0, q0), *P(q1, q1)], outline=255, width=lw)
    ld.line([P(q0, q0), P(q1, q1)], fill=255, width=thin)
    ld.line([P(q1, q0), P(q0, q1)], fill=255, width=thin)
    mid = [P(0.5, q0), P(q1, 0.5), P(0.5, q1), P(q0, 0.5), P(0.5, q0)]
    ld.line(mid, fill=255, width=thin, joint="curve")
    for x, y in mid[:-1]:  # round the diamond's corners
        ld.ellipse([x - thin / 2, y - thin / 2, x + thin / 2, y + thin / 2], fill=255)
    for x, y in [P(q0, q0), P(q1, q0), P(q1, q1), P(q0, q1)]:
        ld.ellipse([x - lw / 2, y - lw / 2, x + lw / 2, y + lw / 2], fill=255)

    # First house (Lagna) lit up: the top diamond.
    qq0, qq1 = 0.5 - 0.1225, 0.5 + 0.1225
    fd.polygon([P(0.5, q0), P(qq1, qq0), P(0.5, 0.5), P(qq0, qq0)], fill=255)

    # Centre: the Sun.
    r_sun = 0.040 * unit
    dd.ellipse([cxp - r_sun, cyp - r_sun, cxp + r_sun, cyp + r_sun], fill=255)

    if mono:
        # Single-colour version for Android 13 themed icons.
        out = Image.new("RGBA", (w, w), (0, 0, 0, 0))
        solid = Image.new("RGBA", (w, w), (255, 255, 255, 255))
        for m, a in ((fill_mask, 150), (line_mask, 255), (dot_mask, 255)):
            layer = Image.new("RGBA", (w, w), (255, 255, 255, 0))
            layer.putalpha(m.point(lambda v, a=a: v * a // 255))
            out = Image.alpha_composite(out, layer)
        del solid
        return out

    gold = gold_gradient(w, w)
    out = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    out = Image.alpha_composite(out, glow(line_mask, 0.02 * unit, GOLD, 0.55))
    out = Image.alpha_composite(out, glow(fill_mask, 0.05 * unit, GOLD, 0.8))
    out = Image.alpha_composite(out, glow(dot_mask, 0.03 * unit, GOLD_LIGHT, 0.9))

    fill_layer = gold.copy()
    fill_layer.putalpha(fill_mask.point(lambda v: v * 95 // 255))
    out = Image.alpha_composite(out, fill_layer)
    for m in (line_mask, dot_mask):
        layer = gold.copy()
        layer.putalpha(m)
        out = Image.alpha_composite(out, layer)
    # Bright core of the sun.
    core = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(core).ellipse(
        [cxp - r_sun * 0.62, cyp - r_sun * 0.62, cxp + r_sun * 0.62, cyp + r_sun * 0.62],
        fill=(255, 246, 214, 255))
    return Image.alpha_composite(out, core)


def save(img, name, size=None, **kw):
    if size and img.size != (size, size):
        img = img.resize((size, size), Image.LANCZOS)
    img.save(OUT / name, **kw)
    print("wrote", OUT / name, img.size)


# ---- 1. Full icon (iOS, legacy Android, web, Windows, Play Store) ----
icon = stars(sky(S, S), count=60, keep_out=0.97)
icon = Image.alpha_composite(icon, emblem(S))
save(icon.convert("RGB"), "icon.png", 1024)
save(icon.convert("RGB"), "play_store_icon.png", 512)

# ---- 2. Android adaptive icon: foreground (safe zone) + background ----
# The visible area is a 66% circle in the middle of the canvas.
# Compact version (no outer band) so the chart stays big at launcher sizes.
# flutter_launcher_icons insets the foreground by 16% per side (it is drawn at
# 68% of the 108dp canvas) and launchers show the central 72dp, so a full-size
# emblem ends up filling about 80% of the visible icon - inside the safe zone.
FG_INSET = 0.16
fg = emblem(S, scale=1.0, band=False)
save(fg, "icon_foreground.png", 1024)
bg = stars(sky(S, S), count=40, keep_out=0.0, seed=5)
save(bg.convert("RGB"), "icon_background.png", 1024)
save(emblem(S, scale=1.0, mono=True, band=False), "icon_monochrome.png", 1024)

# ---- 3. Logo mark on transparent background (for in-app use) ----
save(emblem(S), "logo_mark.png", 1024)

# ---- 4. Play Store feature graphic 1024x500 ----
W, H = 2048, 1000
fgraphic = stars(
    sky(W, H, glow_center=(0.25, 0.5)), count=90, seed=21,
    exclude=[('circle', 540, 500, 480), ('rect', 960, 250, 2048, 700)],
)
mark = emblem(S).resize((900, 900), Image.LANCZOS)
fgraphic.alpha_composite(mark, (90, 50))
d = ImageDraw.Draw(fgraphic)
title_font = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", 172)
tag_font = ImageFont.truetype("C:/Windows/Fonts/georgia.ttf", 58)
name_mask = Image.new("L", (W, H), 0)
ImageDraw.Draw(name_mask).text((1010, 318), "Grahavani", font=title_font, fill=255)
gold = gold_gradient(W, H, top=GOLD_LIGHT, mid=GOLD, bottom=GOLD_DEEP)
layer = gold.copy()
layer.putalpha(name_mask)
fgraphic = Image.alpha_composite(fgraphic, glow(name_mask, 14, GOLD, 0.5))
fgraphic = Image.alpha_composite(fgraphic, layer)
d = ImageDraw.Draw(fgraphic)
d.text((1016, 560), "Your Vedic Kundli & AI Astrologer", font=tag_font, fill=(*IVORY, 235))
d.line([(1016, 530), (1500, 530)], fill=(*GOLD, 170), width=4)
save(fgraphic.convert("RGB"), "feature_graphic.png", None)
fg_small = fgraphic.convert("RGB").resize((1024, 500), Image.LANCZOS)
fg_small.save(OUT / "feature_graphic.png")
print("wrote feature_graphic 1024x500")

# ---- 5. Preview sheet: exactly what a launcher shows ----
def launcher_view(px):
    """Adaptive icon as displayed: foreground inset, central 72/108 visible."""
    canvas = bg.resize((1080, 1080), Image.LANCZOS)
    inner = round(1080 * (1 - 2 * FG_INSET))
    canvas.alpha_composite(fg.resize((inner, inner), Image.LANCZOS), ((1080 - inner) // 2,) * 2)
    return canvas.crop((180, 180, 900, 900)).resize((px, px), Image.LANCZOS).convert("RGB")


sheet = Image.new("RGB", (1500, 520), (30, 30, 40))
sheet.paste(icon.convert("RGB").resize((400, 400), Image.LANCZOS), (40, 60))
big = launcher_view(400)
circle = Image.new("L", (400, 400), 0)
ImageDraw.Draw(circle).ellipse([0, 0, 399, 399], fill=255)
sheet.paste(big, (480, 60), circle)
squircle = Image.new("L", (400, 400), 0)
ImageDraw.Draw(squircle).rounded_rectangle([0, 0, 399, 399], radius=92, fill=255)
sheet.paste(big, (920, 60), squircle)
for i, px in enumerate((96, 64, 48, 32)):
    m = Image.new("L", (px, px), 0)
    ImageDraw.Draw(m).ellipse([0, 0, px - 1, px - 1], fill=255)
    sheet.paste(launcher_view(px), (1340 + (i % 2) * 110, 60 + (i // 2) * 120), m)
sheet.save(OUT / "_preview.png")
print("wrote preview")
