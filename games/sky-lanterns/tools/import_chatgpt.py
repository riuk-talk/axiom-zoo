"""Importe les images ChatGPT déposées dans art/chatgpt/ vers assets/.

Noms attendus (png, jpg ou webp) : lantern, dream_<crane|koi|house|whale|cat|teapot|
umbrella|boat|kite|tree>, spirit_<firefly|fox|crane|tanuki|owl|koi|turtle|butterfly|
peacock|cat|dragon|rabbit|whale|serpent|maker>, bg_sky, village.
Un fichier absent garde le dessin vectoriel du jeu.
Usage : python3 games/sky-lanterns/tools/import_chatgpt.py
"""
import os
import re
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "chatgpt")
DST = os.path.join(HERE, "..", "assets")
SIZES = {"lantern": 256, "dream_": 256, "spirit_": 256}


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
        key = re.sub(r"(-\d+| \(\d+\))$", "", key)
        if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
            continue
        im = Image.open(os.path.join(SRC, f)).convert("RGBA")
        if key == "bg_sky":
            im = cover(im.convert("RGB"), (720, 1280))
        elif key == "village":
            im = im.resize((720, round(im.height * 720 / im.width)), Image.LANCZOS)
            im = im.crop((0, max(0, im.height - 330), 720, im.height))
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
