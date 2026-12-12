"""Importe les images ChatGPT déposées dans art/chatgpt/ vers assets/.

Noms attendus (png, jpg ou webp) :
  bg_<rice|cherry|autumn|snow|jade>       fonds (recadrés en 1080x1920)
  ground_<rice|cherry|autumn|snow|jade>   textures de terre (rendues raccordables, 512x512)
  head_<phoenix|lotus|moon|tea>           têtes de dragon, tournées vers la droite (256)
  body_<phoenix|lotus|moon|tea>           anneau d'écailles du corps (128)
  p_<rocket|mochi|shuriken|lantern|dimsum|kitebomb>   projectiles (128)
  w_<rocket|mochi|shuriken|lantern|dimsum|kites|gong|tail|fire|glider|skip>   icônes d'arsenal (128)
  soul                                    lanterne de l'âme (128)
Un fichier absent garde le dessin vectoriel du jeu.
Usage : python3 games/dragons/tools/import_chatgpt.py
"""
import os
import re
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "chatgpt")
DST = os.path.join(HERE, "..", "assets")
SIZES = {"head_": 256, "body_": 128, "p_": 128, "w_": 128, "soul": 128}


def trim(im):
    box = im.getchannel("A").point(lambda a: 255 if a > 12 else 0).getbbox()
    return im.crop(box) if box else im


def fit(im, side):
    im = trim(im)
    im.thumbnail((side, side), Image.LANCZOS)
    out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    out.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    return out


def cover(im, size):
    k = max(size[0] / im.width, size[1] / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - size[0]) // 2, (im.height - size[1]) // 2
    return im.crop((x, y, x + size[0], y + size[1]))


def seamless(im, side=512):
    """Rend une texture raccordable : on fond l'image avec sa copie décalée d'une demi-taille."""
    a = np.asarray(cover(im.convert("RGB"), (side, side)), dtype=np.float32)
    b = np.roll(np.roll(a, side // 2, 0), side // 2, 1)
    r = np.abs(np.linspace(-1, 1, side))
    w = np.clip((1 - np.maximum(r[:, None], r[None, :])) * 2.2, 0, 1)[..., None]
    return Image.fromarray((a * w + b * (1 - w)).astype(np.uint8))


def main():
    os.makedirs(DST, exist_ok=True)
    done = 0
    for f in sorted(os.listdir(SRC)):
        key, ext = os.path.splitext(f)
        key = re.sub(r"(-\d+| \(\d+\))$", "", key)
        if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
            continue
        im = Image.open(os.path.join(SRC, f)).convert("RGBA")
        if key.startswith("bg_"):
            im = cover(im.convert("RGB"), (1080, 1920))
        elif key.startswith("ground_"):
            im = seamless(im)
        else:
            side = next((v for p, v in SIZES.items() if key.startswith(p)), None)
            if side is None:
                print("ignoré (nom inconnu) :", f)
                continue
            im = fit(im, side)
        im.save(os.path.join(DST, key + ".png"))
        print("ok", key)
        done += 1
    print(done, "image(s) importée(s)")


if __name__ == "__main__":
    main()
