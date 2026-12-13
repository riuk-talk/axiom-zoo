#!/usr/bin/env python3
"""Range les images faites avec ChatGPT (déposées dans art/chatgpt/) dans le jeu.

  tool.png garden.png light.png textile.png sea.png caisses.png  -> planches découpées (slice_sheets.py)
  bust_<perso>[_j|_s|_t].png        -> portrait de dialogue, détouré, 640 × 960 max
  char_<perso>.png, <famille>_<n>.png, gen_<famille>.png -> image seule, détourée, carré 512
  room_<aile>_before.png / _after.png -> art/decors/, puis decor_states.py fabrique les 6 états
Usage : python3 games/lantern-manor/tools/import_chatgpt.py
"""
import os, re, shutil, subprocess, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "art", "chatgpt")
DST = os.path.join(ROOT, "assets")
DECORS = os.path.join(ROOT, "art", "decors")
SHEETS = {"tool", "garden", "light", "textile", "sea", "food", "caisses", "personnages"}


def unwhite(im):
    """Fond uni clair sans transparence -> transparent (remplissage depuis les bords)."""
    a = np.asarray(im).copy()
    if (a[..., 3] < 250).mean() > 0.02:
        return im
    from collections import deque
    h, w = a.shape[:2]
    rgb = a[..., :3].astype(int)
    ref = rgb[0, 0]
    bg = np.abs(rgb - ref).max(-1) < 18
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


def crop(im, pad=4):
    a = np.asarray(im)[..., 3]
    ys, xs = np.where(a > 8)
    if len(xs) == 0:
        return im
    return im.crop((max(xs.min() - pad, 0), max(ys.min() - pad, 0),
                    min(xs.max() + pad + 1, im.width), min(ys.max() + pad + 1, im.height)))


def square(im, side=512):
    s = int(max(im.size) * 1.06)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.paste(im, ((s - im.width) // 2, (s - im.height) // 2), im)
    return sq.resize((side, side), Image.LANCZOS)


def fit(im, mw, mh):
    k = min(mw / im.width, mh / im.height, 1.0)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def main():
    if not os.path.isdir(SRC):
        return
    sheets, rooms = [], False
    for f in sorted(os.listdir(SRC)):
        if not f.lower().endswith(".png"):
            continue
        key = re.sub(r"-\d+$", "", f[:-4].lower())
        path = os.path.join(SRC, f)
        if key in SHEETS:
            sheets.append(path)
        elif re.fullmatch(r"room_[a-z]+_(before|after)", key):
            Image.open(path).convert("RGB").save(os.path.join(DECORS, key + ".png"))
            rooms = True
            print("->", key, "(décor)")
        elif key.startswith("fete_"):
            im = crop(unwhite(Image.open(path).convert("RGBA")))
            fit(im, 640, 640).save(os.path.join(DST, key + ".png"), optimize=True)
            print("->", key)
        elif key == "ui_bg":
            Image.open(path).convert("RGB").resize((768, 1344), Image.LANCZOS).save(os.path.join(DST, key + ".png"), optimize=True)
            print("->", key)
        elif key == "ui_order":
            im = crop(Image.open(path).convert("RGBA"))
            fit(im, 480, 640).save(os.path.join(DST, key + ".png"), optimize=True)
            print("->", key)
        elif re.fullmatch(r"bust_[a-z]+(_[jst])?", key):
            im = crop(unwhite(Image.open(path).convert("RGBA")))
            fit(im, 640, 960).save(os.path.join(DST, key + ".png"), optimize=True)
            print("->", key)
        elif re.fullmatch(r"(char_[a-z]+|(tool|garden|light|textile|sea|food)_[1-8]|gen_[a-z]+)", key):
            im = crop(unwhite(Image.open(path).convert("RGBA")))
            square(im).save(os.path.join(DST, key + ".png"), optimize=True)
            print("->", key)
        else:
            print("nom inconnu, ignoré :", f)
    if sheets:
        subprocess.call([sys.executable, os.path.join(HERE, "slice_sheets.py")] + sheets)
    if rooms:
        subprocess.call([sys.executable, os.path.join(HERE, "decor_states.py")])


if __name__ == "__main__":
    main()
