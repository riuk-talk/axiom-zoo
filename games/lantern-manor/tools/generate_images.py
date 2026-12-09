#!/usr/bin/env python3
"""Génère les images du Manoir des Lanternes avec l'API d'images d'OpenAI.

Usage :
    OPENAI_API_KEY=sk-proj-... python3 tools/generate_images.py            # tout
    OPENAI_API_KEY=... python3 tools/generate_images.py tool_1 light_5      # quelques-unes
    python3 tools/generate_images.py --list                                 # liste sans rien générer
    python3 tools/generate_images.py --manifest                             # après avoir déposé des PNG à la main

Les fichiers déjà présents dans assets/ sont sautés (supprime-les pour les refaire).
Pas de dépendance externe : bibliothèque standard uniquement.
"""
import base64, json, os, sys, time, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets")
MODEL = os.environ.get("IMAGE_MODEL", "gpt-image-1")
QUALITY = os.environ.get("IMAGE_QUALITY", "medium")

STYLE = ("Cozy casual mobile merge game set in an old stone manor with a lighthouse on a Breton cliff. "
         "Soft painted illustration, light outlines, warm late-evening lighting, palette of night blue, "
         "lantern amber and lichen green. No text, no letters, no logo, no frame, no checkerboard.")
ITEM = ("Game item icon, level {lv} of 8 in its chain: {d}. Higher levels are bigger, richer and more detailed. "
        "Three-quarter view, single object centered, filling about 75% of the frame, soft drop shadow, "
        "fully transparent background. ")

CHAINS = {
    "tool": ["a rusty nail", "a small open tin box of nails", "a wooden hammer", "a hand saw",
             "a red metal toolbox", "a miniature carpenter's workbench", "an oak craftsman chest bound with brass",
             "an open golden craftsman chest with shining tools and an amber glow"],
    "garden": ["a single seed", "a green sprout in a mound of soil", "a terracotta pot of lavender", "a bouquet of blue hydrangeas",
               "a green window box full of flowers", "a small rose arch trellis", "a stone fountain with flowers",
               "a miniature glowing Victorian greenhouse"],
    "light": ["a lit matchstick", "a short white candle", "a pewter candlestick", "a brass oil lamp", "a brass sailor lantern",
              "a three-branch golden candelabra", "a crystal chandelier",
              "a radiant lighthouse Fresnel lens"],
    "textile": ["a spool of pink thread", "a ball of pink yarn with knitting needles", "a red silk ribbon bow", "an embroidered pink cushion",
                "a round white lace doily", "a purple velvet curtain on a brass rod", "a folded patchwork quilt",
                "a woven tapestry showing a lighthouse at night"],
    "sea": ["a scallop shell", "an orange starfish", "a message in a green glass bottle", "a fishing net with red and white floats",
            "a brass compass", "a brass telescope on a small stand", "a model sailboat on a wooden stand",
            "a golden ship anchor with a glow"],
}
GENS = {
    "gen_tool": "a wooden building-supplies crate",
    "gen_garden": "a wicker basket with colourful seed packets",
    "gen_light": "a large antique matchbox with red-tipped matches",
    "gen_textile": "a round wicker sewing basket with yarn balls",
    "gen_sea": "a blue fisherman's lobster pot with shells",
}
CHARS = {
    "char_maelle": "Maëlle, 30, chestnut hair in a loose bun, yellow raincoat, curious and warm",
    "char_yann": "Yann, 65, former lighthouse keeper, white beard, navy sailor cap and striped sweater, kind",
    "char_lou": "Lou, 9, girl with two brown buns, blue overalls, mischievous smile",
    "char_odile": "Odile, 70, neighbour, grey hair bun, round glasses, purple shawl, knowing smile",
    "char_gwen": "an old handwritten diary page with a pressed lavender sprig (no readable text)",
    "char_ewen": "an old sealed envelope with a red wax seal and a stamp (no readable text)",
}
ROOMS = {
    "hall": ("grand stone hall full of dust, broken floorboards blocking the door, dark",
             "grand stone hall restored, waxed parquet, a staircase, a portrait, a lit lantern"),
    "garden": ("walled garden overgrown with brambles, dry stone fountain, broken greenhouse",
               "walled garden in bloom with lavender, the fountain running, a restored greenhouse"),
    "library": ("dusty library with boarded window and grey shelves, torn armchair",
                "cosy library with colourful books, open shutters, red armchair, desk with a diary, lit lantern"),
    "tower": ("lighthouse lantern room with broken glass and rusty gears at night",
              "lighthouse lantern room restored, polished lens lit, beam over the sea at night"),
    "boathouse": ("old wooden boathouse, closed door, damaged rowing boat, torn nets, overflowing mailbox",
                  "restored wooden boathouse open on the sea at night, varnished rowing boat, nets, lantern"),
    "attic": ("dark attic with sloped beams, broken round window, closed trunk, dress under a sheet",
              "warm attic lit by five lanterns, round window with stars, open trunk with a portrait, lavender ball gown on a mannequin"),
}


def jobs():
    j = []
    for c, items in CHAINS.items():
        for i, d in enumerate(items, 1):
            j.append((f"{c}_{i}", ITEM.format(lv=i, d=d) + STYLE, "1024x1024", True))
    for n, d in GENS.items():
        j.append((n, "Game item generator icon: " + d + ". Centered, soft drop shadow, fully transparent background. " + STYLE, "1024x1024", True))
    for n, d in CHARS.items():
        j.append((n, "Bust portrait of a game character: " + d + ". Facing slightly to the side, fully transparent background. " + STYLE, "1024x1024", True))
    for r, (b, a) in ROOMS.items():
        j.append((f"room_{r}_before", "Vertical game background scene: " + b + ". " + STYLE, "1024x1536", False))
        j.append((f"room_{r}_after", "Vertical game background scene, same framing as its ruined version: " + a + ". " + STYLE, "1024x1536", False))
    return j


def generate(name, prompt, size, transparent, key):
    body = {"model": MODEL, "prompt": prompt, "size": size, "quality": QUALITY, "n": 1, "output_format": "png"}
    if transparent:
        body["background"] = "transparent"
    req = urllib.request.Request("https://api.openai.com/v1/images/generations", data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", "Authorization": "Bearer " + key})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                data = json.load(r)
            with open(os.path.join(OUT, name + ".png"), "wb") as f:
                f.write(base64.b64decode(data["data"][0]["b64_json"]))
            return True
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")[:200]
            if e.code in (401, 403):
                write_manifest()
                sys.exit(f"{name}: erreur {e.code} — {msg}")
            if e.code == 400:  # prompt refusé ou paramètre invalide : on passe à l'image suivante
                print(f"{name}: refusée (400) — {msg}")
                return False
            if e.code == 429 and ("insufficient_quota" in msg or "billing" in msg):
                # Crédit épuisé : inutile d'insister sur les images suivantes.
                write_manifest()
                sys.exit(f"{name}: quota OpenAI épuisé (429) — {msg}")
            print(f"{name}: erreur {e.code} — {msg} — nouvel essai…")
            retry = e.headers.get("retry-after") if e.headers else None
            if retry and retry.replace(".", "", 1).isdigit():
                time.sleep(min(120, float(retry)))
                continue
        except Exception as e:  # réseau, délai
            print(f"{name}: {e}, nouvel essai…")
        time.sleep(5 * (attempt + 1))
    return False


def main():
    all_jobs = jobs()
    if "--manifest" in sys.argv:  # après un ajout manuel d'images
        os.makedirs(OUT, exist_ok=True)
        return write_manifest()
    if "--list" in sys.argv:
        for n, *_ in all_jobs:
            print(n)
        return
    wanted = [a for a in sys.argv[1:] if not a.startswith("-")]
    key = os.environ.get("OPENAI_API_KEY")
    if not key:
        sys.exit("OPENAI_API_KEY manquante.")
    os.makedirs(OUT, exist_ok=True)
    todo = [j for j in all_jobs if (not wanted or j[0] in wanted) and not os.path.exists(os.path.join(OUT, j[0] + ".png"))]
    print(f"{len(todo)} image(s) à générer avec {MODEL} ({QUALITY}).")
    failed = []
    for i, (n, p, s, t) in enumerate(todo, 1):
        ok = generate(n, p, s, t, key)
        print(f"[{i}/{len(todo)}] {n}: {'ok' if ok else 'ÉCHEC'}")
        if not ok:
            failed.append(n)
    write_manifest()
    if failed:  # le workflow doit apparaître en échec, pas en succès silencieux
        sys.exit(f"{len(failed)} image(s) non générée(s) : {', '.join(failed)}")


def write_manifest():
    """Liste des images présentes : le jeu ne charge que celles-ci."""
    names = sorted(f[:-4] for f in os.listdir(OUT) if f.endswith(".png"))
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(names, f, indent=0)
    print(f"manifest.json : {len(names)} image(s).")


if __name__ == "__main__":
    main()
