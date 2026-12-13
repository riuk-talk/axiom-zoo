"""Prépare les images déposées dans games/zoo/art/chatgpt/ pour le jeu.

Textures de sol (herbe, allée, sols d'enclos) -> ground_*.png 512×512, gardées carrées :
le jeu les projette lui-même sur les losanges de la carte.
Lisière, visiteurs, interface, panneau d'entrée -> découpés, recadrés, réduits.
Usage : python3 games/zoo/tools/import_chatgpt.py
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "chatgpt")
DST = os.path.join(HERE, "..", "assets")

TEXTURES = {
    "herbe": "ground_grass", "allee": "ground_path",
    "sol_jungle": "ground_jungle", "sol_bambou": "ground_bamboo",
    "sol_lotus": "ground_lotus", "sol_neige": "ground_snow",
}
UI_NAMES = ["ui_btn_green", "ui_btn_wood", "ui_panel", "icon_coin",
            "icon_star", "icon_visitor", "icon_heart", "icon_build"]


def src(name):
    p = os.path.join(SRC, name + ".png")
    return Image.open(p).convert("RGBA") if os.path.exists(p) else None


def crop(im, pad=2):
    a = np.asarray(im)[..., 3]
    ys, xs = np.where(a > 8)
    if len(xs) == 0:
        return im
    return im.crop((max(xs.min() - pad, 0), max(ys.min() - pad, 0),
                    min(xs.max() + pad + 1, im.width), min(ys.max() + pad + 1, im.height)))


def fit(im, max_w, max_h):
    s = min(max_w / im.width, max_h / im.height, 1.0)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)


def bands(mask, axis):
    """Plages non vides le long d'un axe (lignes ou colonnes contenant des pixels)."""
    filled = mask.any(axis=axis)
    out, start = [], None
    for i, f in enumerate(filled):
        if f and start is None:
            start = i
        elif not f and start is not None:
            out.append((start, i))
            start = None
    if start is not None:
        out.append((start, len(filled)))
    # fusionne les petits trous (moins de 6 px) : un même objet
    merged = []
    for b in out:
        if merged and b[0] - merged[-1][1] < 6:
            merged[-1] = (merged[-1][0], b[1])
        else:
            merged.append(b)
    return [b for b in merged if b[1] - b[0] > 12]


def slice_sheet(im):
    """Découpe une planche en éléments : par lignes, puis par colonnes dans chaque ligne."""
    a = np.asarray(im)[..., 3] > 8
    parts = []
    for y0, y1 in bands(a, 1):
        row = a[y0:y1]
        for x0, x1 in bands(row, 0):
            parts.append(crop(im.crop((x0, y0, x1, y1))))
    return parts


def unwhite(im):
    """Fond blanc uni (image sans transparence) -> transparent, par remplissage depuis les bords."""
    a = np.asarray(im).copy()
    if (a[..., 3] < 250).mean() > 0.02:
        return im
    from collections import deque
    h, w = a.shape[:2]
    rgb = a[..., :3].astype(int)
    bg = (rgb.min(-1) > 235)
    seen = np.zeros((h, w), bool)
    q = deque([(y, x) for x in range(w) for y in (0, h - 1)] + [(y, x) for y in range(h) for x in (0, w - 1)])
    while q:
        y, x = q.popleft()
        if seen[y, x] or not bg[y, x]:
            continue
        seen[y, x] = True
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx]:
                q.append((ny, nx))
    a[..., 3][seen] = 0
    return Image.fromarray(a)


def clean_alpha(im, floor=48):
    """Efface le voile presque transparent que l'IA laisse autour du sujet (rectangle fantôme)."""
    a = np.asarray(im).copy()
    al = a[..., 3].astype(np.float32)
    al = np.clip((al - floor) / (255 - floor), 0, 1) * 255
    a[..., 3] = al.astype(np.uint8)
    return Image.fromarray(a)


# Images seules, nommées comme la clé du jeu (animal_tiger.png, pagoda.png, mei.png…).
SPRITE_PREFIXES = ("animal_", "prop_")
SPRITES = ["cherry_tree", "chrysanthemums", "bamboo_bench", "stone_lantern", "bonsai", "bamboo_grove",
           "koi_pond", "lion_statue", "pagoda", "bubble_tea", "dumplings", "lantern_shop", "tea_house",
           "gate", "mei"]


def save(im, key):
    im.save(os.path.join(DST, key + ".png"), optimize=True)
    print("->", key, im.size)


def main():
    os.makedirs(DST, exist_ok=True)
    for name, key in TEXTURES.items():
        im = src(name)
        if im is not None:
            save(im.convert("RGB").resize((512, 512), Image.LANCZOS), key)
    for i in range(1, 4):
        im = src(f"lisiere_{i}")
        if im is not None:
            save(fit(crop(im), 320, 320), f"edge_{i}")
    im = src("visiteurs")
    if im is not None:
        for i, part in enumerate(slice_sheet(im)[:8]):
            save(fit(part, 120, 180), f"visitor_{i}")
    im = src("interface")
    if im is not None:
        parts = slice_sheet(im)
        for key, part in zip(UI_NAMES, parts):
            save(fit(part, 320, 200), key)
        if len(parts) != len(UI_NAMES):
            print("attention : planche interface =", len(parts), "éléments")
    for f in sorted(os.listdir(SRC)):
        key = f[:-4]
        if not f.endswith(".png") or not (key in SPRITES or key.startswith(SPRITE_PREFIXES)):
            continue
        im = crop(clean_alpha(unwhite(src(key))))
        save(fit(im, 640, 960) if key == "mei" else fit(im, 512, 512), key)


if __name__ == "__main__":
    main()
