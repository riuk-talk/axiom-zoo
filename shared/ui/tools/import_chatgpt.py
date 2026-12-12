"""Importe l'interface commune (art/chatgpt/) vers assets/, à la bonne taille pour le découpage en 9 parties.

ui_panel 256x256, ui_button* 256x96, ui_toast 384x80, ui_bar 512x64, ic_* 128x128.
Usage : python3 shared/ui/tools/import_chatgpt.py
"""
import os
import re
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "chatgpt")
DST = os.path.join(HERE, "..", "assets")
SIZES = {"ui_panel": (256, 256), "ui_button": (256, 96), "ui_toast": (384, 80), "ui_bar": (512, 64), "ic_": (128, 128)}


def main():
    os.makedirs(DST, exist_ok=True)
    n = 0
    for f in sorted(os.listdir(SRC)):
        key, ext = os.path.splitext(f)
        key = re.sub(r"(-\d+| \(\d+\))$", "", key)
        if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
            continue
        size = next((v for p, v in SIZES.items() if key.startswith(p)), None)
        if size is None:
            print("ignoré :", f)
            continue
        im = Image.open(os.path.join(SRC, f)).convert("RGBA")
        im = im.resize(size, Image.LANCZOS)
        im.save(os.path.join(DST, key + ".png"))
        n += 1
    print(n, "image(s) importée(s)")


if __name__ == "__main__":
    main()
