#!/usr/bin/env python3
"""Génère l'icône Bomoko Package et la place dans tous les dossiers mipmap.

Usage :  python3 tools/generate_icon.py     (nécessite Pillow + numpy)
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
BASE = 1024  # taille de travail (couche adaptive 108dp)

# densité -> (taille icône legacy 48dp, taille couche adaptive 108dp)
DENSITIES = {
    "mdpi": (48, 108),
    "hdpi": (72, 162),
    "xhdpi": (96, 216),
    "xxhdpi": (144, 324),
    "xxxhdpi": (192, 432),
}


def gradient_background(size: int) -> Image.Image:
    """Dégradé diagonal indigo -> violet -> cyan + halo lumineux."""
    stops = [
        (0.00, (79, 70, 229)),    # indigo
        (0.50, (124, 58, 237)),   # violet
        (1.00, (6, 182, 212)),    # cyan
    ]
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    t = (x + y) / (2.0 * (size - 1))
    out = np.zeros((size, size, 3), dtype=np.float32)
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        m = (t >= t0) & (t <= t1)
        k = ((t - t0) / (t1 - t0))[m][:, None]
        out[m] = np.array(c0) * (1 - k) + np.array(c1) * k
    # halo en haut à gauche
    d = np.sqrt((x - size * 0.28) ** 2 + (y - size * 0.22) ** 2) / (size * 0.65)
    glow = np.clip(1 - d, 0, 1) ** 2 * 0.22
    out = out * (1 - glow[..., None]) + 255 * glow[..., None]
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    return img


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def cube_layer(size: int, mono: bool = False) -> Image.Image:
    """Cube isométrique (colis) avec ruban ambré, centré dans la zone sûre."""
    s = 4  # sur-échantillonnage
    n = size * s
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = n / 2, n / 2 + n * 0.012
    R = n * 0.265
    k = math.sqrt(3) / 2
    top = (cx, cy - R)
    ur = (cx + R * k, cy - R / 2)
    lr = (cx + R * k, cy + R / 2)
    bot = (cx, cy + R)
    ll = (cx - R * k, cy + R / 2)
    ul = (cx - R * k, cy - R / 2)
    ctr = (cx, cy)

    if mono:
        col_top = col_left = col_right = (255, 255, 255, 255)
    else:
        col_top = (255, 255, 255, 255)
        col_left = (226, 219, 255, 255)
        col_right = (190, 178, 252, 255)

    d.polygon([top, ur, ctr, ul], fill=col_top)
    d.polygon([ul, ctr, bot, ll], fill=col_left)
    d.polygon([ctr, ur, lr, bot], fill=col_right)

    if not mono:
        # ruban ambré : traverse la face du dessus puis descend sur la face gauche
        vx, vy = ur[0] - top[0], ur[1] - top[1]
        L = math.hypot(vx, vy)
        vx, vy = vx / L, vy / L
        w = R * 0.17
        a = lerp(top, ur, 0.5)   # milieu de l'arête haut-droite
        b = lerp(ul, ctr, 0.5)   # milieu de l'arête gauche de la face du dessus
        tape = [
            (a[0] - vx * w, a[1] - vy * w),
            (a[0] + vx * w, a[1] + vy * w),
            (b[0] + vx * w, b[1] + vy * w),
            (b[0] - vx * w, b[1] - vy * w),
        ]
        d.polygon(tape, fill=(255, 205, 90, 255))
        left_tape = [
            (b[0] - vx * w, b[1] - vy * w),
            (b[0] + vx * w, b[1] + vy * w),
            (b[0] + vx * w, b[1] + vy * w + R),
            (b[0] - vx * w, b[1] - vy * w + R),
        ]
        d.polygon(left_tape, fill=(245, 166, 35, 255))
        # arêtes douces
        for p, q in [(ul, ctr), (ctr, ur), (ctr, bot)]:
            d.line([p, q], fill=(255, 255, 255, 90), width=max(2, int(n * 0.004)))

    return img.resize((size, size), Image.LANCZOS)


def shadow_layer(size: int) -> Image.Image:
    n = size
    sh = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    d.ellipse([n * 0.26, n * 0.70, n * 0.74, n * 0.80], fill=(20, 10, 70, 120))
    return sh.filter(ImageFilter.GaussianBlur(n * 0.025))


def rounded_mask(size: int, radius_ratio: float) -> Image.Image:
    s = 4
    m = Image.new("L", (size * s, size * s), 0)
    r = size * s * radius_ratio
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * s - 1, size * s - 1], r, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def circle_mask(size: int) -> Image.Image:
    s = 4
    m = Image.new("L", (size * s, size * s), 0)
    ImageDraw.Draw(m).ellipse([0, 0, size * s - 1, size * s - 1], fill=255)
    return m.resize((size, size), Image.LANCZOS)


def legacy_icon(size: int, shape: str) -> Image.Image:
    """Icône classique : fond + ombre + cube. La couche adaptive couvre 108dp ;
    l'icône legacy ne montre que 72/108 -> on agrandit le cube en conséquence."""
    big = BASE
    bg = gradient_background(big)
    comp = Image.alpha_composite(bg, shadow_layer(big))
    comp = Image.alpha_composite(comp, cube_layer(big))
    # recadrage sur la zone 72/108 centrale puis redimensionnement
    crop = int(big * 72 / 108)
    off = (big - crop) // 2
    comp = comp.crop((off, off, off + crop, off + crop)).resize((size, size), Image.LANCZOS)
    mask = rounded_mask(size, 0.22) if shape == "square" else circle_mask(size)
    comp.putalpha(mask)
    return comp


def save(img: Image.Image, path: str):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


def main():
    bg_full = gradient_background(BASE)
    fg_full = Image.alpha_composite(shadow_layer(BASE), cube_layer(BASE))
    mono_full = cube_layer(BASE, mono=True)

    for dens, (legacy, adaptive) in DENSITIES.items():
        folder = os.path.join(RES, f"mipmap-{dens}")
        save(legacy_icon(legacy, "square"), os.path.join(folder, "ic_launcher.png"))
        save(legacy_icon(legacy, "round"), os.path.join(folder, "ic_launcher_round.png"))
        save(bg_full.resize((adaptive, adaptive), Image.LANCZOS).convert("RGB"),
             os.path.join(folder, "ic_launcher_background.png"))
        save(fg_full.resize((adaptive, adaptive), Image.LANCZOS),
             os.path.join(folder, "ic_launcher_foreground.png"))
        save(mono_full.resize((adaptive, adaptive), Image.LANCZOS),
             os.path.join(folder, "ic_launcher_monochrome.png"))

    # icônes adaptives (API 26+) ; la balise monochrome sert aux icônes thématiques (API 33+)
    xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""
    any_dir = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(any_dir, exist_ok=True)
    for name in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(any_dir, name), "w", encoding="utf-8") as f:
            f.write(xml)

    # logo pour le splash Flutter + icône Play Store + aperçu
    logo = legacy_icon(512, "square")
    save(logo, os.path.join(ROOT, "assets", "logo.png"))
    save(legacy_icon(512, "square"), os.path.join(ROOT, "store", "ic_launcher_512.png"))
    save(legacy_icon(1024, "square"), os.path.join(ROOT, "store", "icon_preview_1024.png"))
    print("Icônes générées dans", RES)


if __name__ == "__main__":
    main()
