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
    "tool": ["a rusty nail", "a handful of nails in a small tin box", "a wooden hammer", "a hand saw",
             "a metal toolbox", "a miniature carpenter's workbench", "an oak craftsman chest bound with brass",
             "an open craftsman chest with golden tools and an amber glow"],
    "garden": ["a single seed", "a sprout in soil", "a pot of lavender", "a bouquet of blue hydrangeas",
               "a flower window box", "a small climbing rose on a trellis", "a flowered stone fountain",
               "a miniature glowing Victorian greenhouse"],
    "light": ["a matchstick", "a short candle", "a pewter candlestick", "an oil lamp", "a brass sailor lantern",
              "a three-branch candelabra", "a large crystal chandelier",
              "a radiant lighthouse Fresnel lens"],
}
GENS = {
    "gen_tool": "a wooden crate overflowing with building supplies",
    "gen_garden": "a wicker basket with seed packets",
    "gen_light": "a large antique matchbox",
}
CHARS = {
    "char_maelle": "Maëlle, 30, chestnut hair in a loose bun, yellow raincoat, curious look",
    "char_yann": "Yann, 60, former lighthouse keeper, white beard, navy sailor sweater, kind",
    "char_lou": "Lou, 9, girl in overalls holding a sketchbook, mischievous",
    "char_odile": "Odile, 70, neighbour, shawl and glasses, knowing smile",
}
ROOMS = {
    "hall": ("grand stone hall full of dust and broken floorboards, dark",
             "grand stone hall restored, waxed parquet, a lit lantern"),
    "garden": ("walled garden overgrown with brambles, dry stone fountain",
               "walled garden in bloom with lavender, the fountain running"),
    "tower": ("lighthouse lantern room with broken glass at night",
              "lighthouse lantern room restored, lens lit, beam over the sea at night"),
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
