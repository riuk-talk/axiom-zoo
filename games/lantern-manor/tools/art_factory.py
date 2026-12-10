#!/usr/bin/env python3
"""Atelier graphique automatique du Manoir des Lanternes.

Génère les images décrites dans art/spec.json avec un modèle d'image libre
(Z-Image-Turbo, licence Apache 2.0) via stable-diffusion.cpp, sur processeur.
Tourne dans GitHub Actions : aucune clé, aucun budget.

  gen      --shard I --of N : génère la part I des images (une par graine)
  sheet                     : planche-contact de tout art/out (pour la relecture)
  promote                   : copie les images choisies (art/picks.json) dans assets/

Sorties : art/out/<clé>__s<graine>.png (déjà détourées pour objets et bustes).
"""
import argparse
import json
import os
import subprocess
import sys
import time

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from slice_sheets import matte  # même détourage que pour les planches ChatGPT

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
OUT = os.path.join(ART, "out")
ASSETS = os.path.join(ROOT, "assets")


def use_game(path):
    """Sert aussi aux autres jeux : --game games/zoo lit games/zoo/art/spec.json."""
    global ROOT, ART, OUT, ASSETS
    ROOT = os.path.abspath(path)
    ART = os.path.join(ROOT, "art")
    OUT = os.path.join(ART, "out")
    ASSETS = os.path.join(ROOT, "assets")


def load_spec():
    with open(os.path.join(ART, "spec.json"), encoding="utf-8") as f:
        return json.load(f)


def full_prompt(spec, job, prompt=None):
    parts = [prompt or job["prompt"], spec["style"]]
    if job["kind"] in ("item", "bust", "ui", "sprite"):
        parts.append(spec["isolated"])
    elif job["kind"] == "room":
        parts.append(spec.get("room", ""))
    return ", ".join(x for x in parts if x)


def tasks(spec, only):
    out = []
    for job in spec["jobs"]:
        if only and job["key"] not in only:
            continue
        if job.get("chain"):
            out.append((job, job.get("seed", 1)))
            continue
        for seed in job.get("seeds", [1]):
            out.append((job, seed))
    return out


def main_band(rgba):
    """Garde la bande verticale opaque la plus haute (retire l'ombre portée détachée)."""
    a = rgba.getchannel("A")
    w, h = a.size
    rows = [sum(1 for v in a.crop((0, y, w, y + 1)).getdata() if v > 24) > w * 0.02 for y in range(h)]
    best, start = (0, h), None
    for y, on in enumerate(rows + [False]):
        if on and start is None:
            start = y
        elif not on and start is not None:
            if y - start > best[1] - best[0] or best == (0, h):
                best = (start, y)
            start = None
    return rgba.crop((0, best[0], w, best[1]))


def post(job, raw_path, dst):
    img = Image.open(raw_path).convert("RGB")
    kind = job["kind"]
    if kind in ("item", "bust"):
        rgba = matte(img)
        box = rgba.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox() or (0, 0, *img.size)
        rgba = rgba.crop(box)
        if kind == "item":
            side = int(max(rgba.size) * 1.08)
            can = Image.new("RGBA", (side, side), (0, 0, 0, 0))
            can.paste(rgba, ((side - rgba.width) // 2, (side - rgba.height) // 2))
            rgba = can.resize((512, 512), Image.LANCZOS)
        else:
            rgba.thumbnail((768, 1024), Image.LANCZOS)
        rgba.save(dst)
    elif kind == "sprite":
        # objet détouré, proportions gardées, 512 px au plus grand côté
        rgba = matte(img)
        box = rgba.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox() or (0, 0, *img.size)
        rgba = rgba.crop(box)
        rgba.thumbnail((512, 512), Image.LANCZOS)
        rgba.save(dst)
    elif kind == "ui":
        rgba = main_band(matte(img))
        box = rgba.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        (rgba.crop(box) if box else rgba).save(dst)
    else:
        img.save(dst)


def gen(args):
    spec = load_spec()
    todo = tasks(spec, set(args.only.split(",")) if args.only else None)
    mine = todo[args.shard::args.of]
    os.makedirs(OUT, exist_ok=True)
    raw_dir = os.path.join(ART, "raw")
    os.makedirs(raw_dir, exist_ok=True)
    m = args.models
    log = []
    for job, seed in mine:
        if job.get("chain"):
            log += run_chain(args, spec, job, seed, raw_dir)
            continue
        name = f"{job['key']}__s{seed}"
        log.append(run_one(args, spec, job, seed, raw_dir, name, full_prompt(spec, job)))
    with open(os.path.join(OUT, f"log_{args.shard}.json"), "w") as f:
        json.dump(log, f, indent=1)
    if any(not e["ok"] for e in log):
        sys.exit(1)


def sd_cmd(args, job, prompt, seed, raw, init=None, mask=None, strength=None):
    m = args.models
    cmd = [args.sd,
           "--diffusion-model", os.path.join(m, "z_image_turbo.gguf"),
           "--vae", os.path.join(m, "ae.safetensors"),
           "--llm", os.path.join(m, "qwen3_4b.gguf"),
           "-p", prompt,
           "--cfg-scale", "1.0", "--steps", str(job.get("steps_n", 8)),
           "-W", str(job["w"]), "-H", str(job["h"]),
           "--seed", str(seed), "-t", str(os.cpu_count() or 4),
           "--diffusion-fa", "--vae-tiling", "-o", raw]
    if init:
        cmd += ["-i", init, "--strength", str(strength)]
    if mask:
        cmd += ["--mask", mask]
    return cmd


def run_one(args, spec, job, seed, raw_dir, name, prompt, init=None, mask_box=None, strength=None, post_out=True):
    raw = os.path.join(raw_dir, name + ".png")
    mask_path = None
    if mask_box:
        mask_path = os.path.join(raw_dir, name + "_mask.png")
        feathered_mask(job["w"], job["h"], mask_box).save(mask_path)
    t = time.time()
    r = subprocess.run(sd_cmd(args, job, prompt, seed, raw, init, mask_path, strength), capture_output=True, text=True)
    dt = time.time() - t
    if r.returncode != 0 or not os.path.exists(raw):
        print(r.stdout[-3000:], r.stderr[-3000:])
        print(f"ECHEC {name} ({dt:.0f} s)", flush=True)
        return {"name": name, "ok": False, "sec": round(dt)}
    if mask_path:
        # recollage exact : hors du masque, l'image précédente reste identique au pixel près
        src = Image.open(init).convert("RGB").resize((job["w"], job["h"]))
        new = Image.open(raw).convert("RGB").resize((job["w"], job["h"]))
        Image.composite(new, src, Image.open(mask_path)).save(raw)
    if post_out:
        post(job, raw, os.path.join(OUT, name + ".png"))
    print(f"OK {name} en {dt:.0f} s", flush=True)
    return {"name": name, "ok": True, "sec": round(dt)}


def feathered_mask(w, h, box):
    from PIL import ImageFilter
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rectangle([box[0] * w, box[1] * h, box[2] * w, box[3] * h], fill=255)
    return m.filter(ImageFilter.GaussianBlur(max(w, h) * 0.02))


def run_chain(args, spec, job, seed, raw_dir):
    """Image de base puis variantes : chaque étape repart de la précédente (pièces)
    ou de la base (expressions), en ne repeignant que la zone masquée."""
    key = job["key"]
    room = job["kind"] == "room"
    base_name = f"{key}_0" if room else key
    log = [run_one(args, spec, job, seed, raw_dir, base_name, full_prompt(spec, job))]
    if not log[0]["ok"]:
        return log
    prev = os.path.join(raw_dir, base_name + ".png")
    base = prev
    for i, st in enumerate(job.get("steps", [])):
        name = f"{key}_{i + 1}" if room else f"{key}_{st['suffix']}"
        init = base if st.get("from") == "base" else prev
        e = run_one(args, spec, job, seed + 1 + i, raw_dir, name, full_prompt(spec, job, st["prompt"]),
                    init=init, mask_box=st.get("mask"), strength=st.get("strength", 0.8))
        log.append(e)
        if not e["ok"]:
            break
        if st.get("from") != "base":
            prev = os.path.join(raw_dir, name + ".png")
    return log


def sheet(_args):
    files = sorted(f for f in os.listdir(OUT) if f.endswith(".png"))
    if not files:
        return
    cell, cols = 320, 4
    rows = (len(files) + cols - 1) // cols
    can = Image.new("RGB", (cols * cell, rows * (cell + 22)), (22, 40, 56))
    d = ImageDraw.Draw(can)
    for i, f in enumerate(files):
        im = Image.open(os.path.join(OUT, f)).convert("RGBA")
        im.thumbnail((cell - 12, cell - 12))
        x, y = (i % cols) * cell, (i // cols) * (cell + 22)
        can.paste(im, (x + (cell - im.width) // 2, y + 6 + (cell - 12 - im.height) // 2), im)
        d.text((x + 8, y + cell + 4), f[:-4], fill=(240, 220, 170))
    can.save(os.path.join(ART, "planche_contact.png"))


def promote(_args):
    os.makedirs(ASSETS, exist_ok=True)
    # les images des chaînes (pièces, bustes, interface) vont directement dans le jeu
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".png") and "__s" not in f:
            Image.open(os.path.join(OUT, f)).save(os.path.join(ASSETS, f))
            print("->", f[:-4])
    path = os.path.join(ART, "picks.json")
    picks = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            picks = json.load(f)
    spec = load_spec()
    if spec.get("auto_pick"):
        # sans choix humain : la première graine produite part dans le jeu
        for job in spec["jobs"]:
            if not job.get("chain") and job["key"] not in picks:
                for seed in job.get("seeds", [1]):
                    if os.path.exists(os.path.join(OUT, f"{job['key']}__s{seed}.png")):
                        picks[job["key"]] = seed
                        break
    for key, seed in picks.items():
        src = os.path.join(OUT, f"{key}__s{seed}.png")
        if os.path.exists(src):
            Image.open(src).save(os.path.join(ASSETS, key + ".png"))
            print("->", key)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("cmd", choices=["gen", "sheet", "promote"])
    p.add_argument("--shard", type=int, default=0)
    p.add_argument("--of", type=int, default=1)
    p.add_argument("--only", default="")
    p.add_argument("--sd", default="sd-cli")
    p.add_argument("--models", default="models")
    p.add_argument("--game", default="")
    a = p.parse_args()
    if a.game:
        use_game(a.game)
    {"gen": gen, "sheet": sheet, "promote": promote}[a.cmd](a)
