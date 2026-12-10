"""Remplace les ombres pâles peintes par l'IA (blanc-bleu) par une ombre sombre translucide.
Usage : python3 games/zoo/tools/fix_shadows.py  (traite games/zoo/assets/<clé>.png)"""
import os, sys
import numpy as np
from PIL import Image

KEYS = ["tree", "palm", "bush", "bench", "gate",
        "prop_acacia", "prop_bamboo", "prop_reeds"]
DIR = os.path.join(os.path.dirname(__file__), "..", "assets")

def fix(path):
    im = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0
    rgb, a = im[..., :3], im[..., 3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    h = im.shape[0]
    rows = np.arange(h)[:, None] / h
    pale = (mx > 0.72) & (sat < 0.22) & (a > 0.02) & (rows > 0.55)
    out = im.copy()
    out[..., :3][pale] = [0.08, 0.14, 0.06]
    out[..., 3][pale] = a[pale] * 0.28
    Image.fromarray((out * 255).astype(np.uint8)).save(path)
    return int(pale.sum())

if __name__ == "__main__":
    for k in sys.argv[1:] or KEYS:
        p = os.path.join(DIR, k + ".png")
        if os.path.exists(p):
            print(k, fix(p))
