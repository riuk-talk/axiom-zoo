#!/usr/bin/env python3
"""Fabrique les 6 états de chaque pièce à partir d'une paire avant/après alignée.

art/decors/room_<aile>_before.png + room_<aile>_after.png + zones.json
→ assets/room_<aile>_0.png (ruine) … room_<aile>_5.png (restaurée, lanterne allumée).
L'état k révèle l'« après » sur les zones des k premières tâches (masque adouci),
l'état 5 est l'« après » entier. Aucune IA : déterministe, refait en une seconde.
"""
import json, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "decors")
DST = os.path.join(ROOT, "assets")
W, H = 640, 960


def load(name):
    return Image.open(os.path.join(SRC, name)).convert("RGB").resize((W, H), Image.LANCZOS)


def main():
    zones = json.load(open(os.path.join(SRC, "zones.json")))
    for wing, steps in zones.items():
        if wing.startswith("_"):
            continue
        before, after = load(f"room_{wing}_before.png"), load(f"room_{wing}_after.png")
        mask = Image.new("L", (W, H), 0)
        draw = ImageDraw.Draw(mask)
        before.save(os.path.join(DST, f"room_{wing}_0.png"))
        for k, boxes in enumerate(steps, start=1):
            for x0, y0, x1, y1 in boxes:
                draw.rectangle([x0 * W, y0 * H, x1 * W, y1 * H], fill=255)
            soft = mask.filter(ImageFilter.GaussianBlur(W * 0.035))
            Image.composite(after, before, soft).save(os.path.join(DST, f"room_{wing}_{k}.png"))
        after.save(os.path.join(DST, f"room_{wing}_5.png"))
        print(wing, "ok")


if __name__ == "__main__":
    main()
