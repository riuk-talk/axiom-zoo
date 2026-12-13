#!/usr/bin/env python3
"""Découpe les planches faites avec ChatGPT en images séparées pour le jeu.

Dépose une planche dans assets/planches/ avec l'un de ces noms :
    tool.png garden.png light.png textile.png sea.png   -> 8 objets (niveaux 1 à 8, lus de gauche à droite puis de haut en bas)
    caisses.png                                          -> 5 caisses (Atelier, Jardin, Lumière, Soieries, Port)
    personnages.png                                      -> 6 portraits (Hana, Kenji, Momo, Sumiko, journal, lettre)

Usage : python3 tools/slice_sheets.py [planche.png ...]   (sans argument : toutes les planches)
Les objets sont repérés automatiquement (fond transparent ou fond uni), triés par ligne puis par colonne,
détourés, centrés dans un carré de 512 px et enregistrés dans assets/ (en remplaçant l'existant).
Dépendances : Pillow, numpy.
"""
import os, sys
from collections import deque
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
SHEETS = os.path.join(ASSETS, "planches")
SIZE = 512

NAMES = {c: [f"{c}_{i}" for i in range(1, 9)] for c in ["tool", "garden", "light", "textile", "sea", "food"]}
NAMES["caisses"] = ["gen_tool", "gen_garden", "gen_light", "gen_textile", "gen_sea"]
NAMES["personnages"] = ["char_maelle", "char_yann", "char_lou", "char_odile", "char_gwen", "char_ewen"]


def foreground(img):
    """Masque des pixels « objet » et couleur de fond (None si fond transparent)."""
    a = np.asarray(img).astype(np.int32)
    alpha = a[:, :, 3]
    if (alpha < 200).mean() > 0.15:
        return alpha > 60, None
    border = np.concatenate([a[0, :, :3], a[-1, :, :3], a[:, 0, :3], a[:, -1, :3]])
    bg = np.median(border, axis=0)
    dist = np.abs(a[:, :, :3] - bg).sum(axis=2)
    return dist > 60, bg


def components(mask, want):
    """Composantes connexes sur une version réduite du masque ; renvoie les `want` plus grandes (boîtes pleine résolution)."""
    h, w = mask.shape
    f = max(1, int(max(h, w) / 360))
    small = mask[: h - h % f, : w - w % f].reshape(h // f, f, w // f, f).max(axis=(1, 3))
    # dilatation pour recoller les morceaux d'un même objet (flamme, reflets…)
    d = small.copy()
    for dy in (-2, -1, 0, 1, 2):
        for dx in (-2, -1, 0, 1, 2):
            d |= np.roll(np.roll(small, dy, 0), dx, 1)
    H, W = d.shape
    seen = np.zeros_like(d, dtype=bool)
    comps = []
    for y in range(H):
        for x in range(W):
            if d[y, x] and not seen[y, x]:
                q = deque([(y, x)])
                seen[y, x] = True
                y0 = y1 = y
                x0 = x1 = x
                n = 0
                while q:
                    cy, cx = q.popleft()
                    n += 1
                    y0, y1, x0, x1 = min(y0, cy), max(y1, cy), min(x0, cx), max(x1, cx)
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < H and 0 <= nx < W and d[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            q.append((ny, nx))
                comps.append((n, (x0 * f, y0 * f, (x1 + 1) * f, (y1 + 1) * f)))
    comps.sort(key=lambda c: -c[0])
    main = [list(c[1]) for c in comps[:want]]
    # rattache les petits morceaux détachés (flamme, étincelle, reflet) à l'objet le plus proche
    for n, (x0, y0, x1, y1) in comps[want:]:
        if n < 3 or not main:
            continue
        def gap(b):
            dx = max(b[0] - x1, x0 - b[2], 0)
            dy = max(b[1] - y1, y0 - b[3], 0)
            return (dx * dx + dy * dy) ** 0.5
        best = min(main, key=gap)
        if gap(best) < 0.35 * max(best[2] - best[0], best[3] - best[1]):
            best[0], best[1] = min(best[0], x0), min(best[1], y0)
            best[2], best[3] = max(best[2], x1), max(best[3], y1)
    return [tuple(b) for b in main]


def reading_order(boxes):
    """Trie par lignes (centres verticaux proches) puis de gauche à droite."""
    boxes = sorted(boxes, key=lambda b: (b[1] + b[3]) / 2)
    rows = []
    for b in boxes:
        cy = (b[1] + b[3]) / 2
        hgt = b[3] - b[1]
        if rows and abs(cy - rows[-1]["cy"]) < max(hgt, rows[-1]["h"]) * 0.5:
            rows[-1]["items"].append(b)
        else:
            rows.append({"cy": cy, "h": hgt, "items": [b]})
    out = []
    for r in rows:
        out += sorted(r["items"], key=lambda b: b[0])
    return out


LO, HI = 16, 80   # écart au fond : <= LO transparent, >= HI opaque, entre les deux bord adouci


def matte(crop):
    """Détourage d'un objet sur fond uni : on efface le fond relié aux bords, avec un bord progressif.
    L'intérieur de l'objet (même s'il a la couleur du fond) est conservé."""
    a = np.asarray(crop).astype(np.float32)
    ch, cw = a.shape[:2]
    rgb = a[:, :, :3]
    border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    bg = np.median(border, axis=0)          # fond estimé autour de cet objet (la planche peut être dégradée)
    dist = np.abs(rgb - bg).sum(axis=2)
    near = dist < HI
    reach = np.zeros((ch, cw), dtype=bool)
    q = deque()
    for y in range(ch):
        for x in (0, cw - 1):
            if near[y, x] and not reach[y, x]:
                reach[y, x] = True
                q.append((y, x))
    for x in range(cw):
        for y in (0, ch - 1):
            if near[y, x] and not reach[y, x]:
                reach[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
            if 0 <= ny < ch and 0 <= nx < cw and near[ny, nx] and not reach[ny, nx]:
                reach[ny, nx] = True
                q.append((ny, nx))
    alpha = np.where(reach, np.clip((dist - LO) / (HI - LO), 0.0, 1.0), 1.0)
    # retire la teinte du fond des pixels semi-transparents (pas de liseré crème sur fond sombre)
    safe = np.maximum(alpha, 1e-3)[:, :, None]
    unmixed = np.clip((rgb - (1.0 - alpha[:, :, None]) * bg) / safe, 0, 255)
    rgb_out = np.where(alpha[:, :, None] < 1.0, unmixed, rgb)
    out = np.dstack([rgb_out, alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def cut(img, box, bg):
    w, h = img.size
    x0, y0, x1, y1 = box
    m = int(max(x1 - x0, y1 - y0) * 0.04)
    crop = img.crop((max(0, x0 - m), max(0, y0 - m), min(w, x1 + m), min(h, y1 + m))).convert("RGBA")
    if bg is not None:
        crop = matte(crop)
    side = int(max(crop.size) * 1.08)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(crop, ((side - crop.size[0]) // 2, (side - crop.size[1]) // 2), crop)
    return sq.resize((SIZE, SIZE), Image.LANCZOS)


def slice_sheet(path):
    key = os.path.splitext(os.path.basename(path))[0].lower()
    if key not in NAMES:
        print(f"{os.path.basename(path)} : nom inconnu, attendu l'un de {', '.join(n + '.png' for n in NAMES)}")
        return False
    names = NAMES[key]
    img = Image.open(path).convert("RGBA")
    mask, bg = foreground(img)
    boxes = components(mask, len(names))
    if len(boxes) < len(names):
        print(f"{key} : seulement {len(boxes)} objet(s) trouvé(s) sur {len(names)}. Écarte davantage les objets sur la planche.")
        return False
    for name, box in zip(names, reading_order(boxes)):
        cut(img, box, bg).save(os.path.join(ASSETS, name + ".png"))
        print(f"  {name}.png")
    print(f"{key} : {len(names)} image(s) créée(s).")
    return True


def main():
    paths = sys.argv[1:]
    if not paths and os.path.isdir(SHEETS):
        paths = [os.path.join(SHEETS, f) for f in sorted(os.listdir(SHEETS)) if f.lower().endswith(".png")]
    ok = all([slice_sheet(p) for p in paths])
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
