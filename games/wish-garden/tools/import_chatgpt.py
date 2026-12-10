"""Importe les images ChatGPT déposées dans art/chatgpt/ vers assets/.

Noms attendus (png, jpg ou webp) : el_stone, el_bell, el_lantern, el_bamboo,
el_lotus, el_koi, el_gong, sym_lantern, sym_koi, sym_cat, sym_ingot, sym_jade,
coin, bg_spring, bg_summer, bg_autumn, bg_winter.
Un fichier absent garde le dessin vectoriel du jeu.
Usage : python3 games/wish-garden/tools/import_chatgpt.py
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "chatgpt")
DST = os.path.join(HERE, "..", "assets")
SIZES = {"el_": 256, "sym_": 128, "coin": 64}
BG = (720, 1280)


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


def main():
    os.makedirs(DST, exist_ok=True)
    done = 0
    for f in sorted(os.listdir(SRC)):
        key, ext = os.path.splitext(f)
        if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
            continue
        im = Image.open(os.path.join(SRC, f)).convert("RGBA")
        if key.startswith("bg_"):
            im = cover(im.convert("RGB"), BG)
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
