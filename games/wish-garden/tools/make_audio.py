#!/usr/bin/env python3
"""Synthétise les sons et la musique du Jardin des Vœux (aucun fichier externe, aucun coût).

Ambiance : koto doux (corde pincée), clochettes, gong, eau. Gamme pentatonique.
Usage : python3 games/wish-garden/tools/make_audio.py   (nécessite numpy et ffmpeg)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "zoo", "tools"))
import numpy as np
import make_audio as base   # outils communs : t, env, bell, pluck, lowpass, mix, save, note

base.OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
t, env, bell, pluck, lowpass, mix, save, note = base.t, base.env, base.bell, base.pluck, base.lowpass, base.mix, base.save, base.note
SR = base.SR
rng = np.random.default_rng(7)
PENTA = [0, 2, 4, 7, 9]


def gong(f=110.0, d=3.0):
    x = t(d)
    parts = [(1.0, 1.0), (1.47, 0.6), (2.09, 0.45), (2.56, 0.3), (3.3, 0.2), (4.1, 0.12)]
    s = sum(a * np.sin(2 * np.pi * f * m * x + 3 * np.sin(2 * np.pi * 0.7 * x)) * np.exp(-x / (1.4 / m ** 0.5)) for m, a in parts)
    return s * env(len(x), 0.004, 10)


def splash(d=0.35):
    n = int(SR * d)
    w = rng.uniform(-1, 1, n)
    return lowpass(w, 0.25) * env(n, 0.002, 0.08) + 0.3 * np.sin(2 * np.pi * (700 - 900 * t(d)) * t(d)) * env(n, 0.001, 0.05)


def sfx():
    x = t(0.12)
    save("drop", mix((0, bell(note(36), 0.25, 0.05) * 0.6), (0, np.sin(2 * np.pi * 2400 * x) * env(len(x), 0.001, 0.02) * 0.3)), 0.45)
    save("tick", bell(note(43), 0.12, 0.025), 0.35)
    save("bell", mix((0, bell(note(31), 1.0, 0.35, 1.3)), (0.0, bell(note(38), 0.8, 0.25) * 0.4)), 0.55)
    save("lantern", mix((0, pluck(note(24), 0.8)), (0.03, bell(note(36), 0.5, 0.12) * 0.4)), 0.55)
    save("cup", mix((0, bell(note(28), 0.6, 0.15)), (0.07, bell(note(33), 0.7, 0.2))), 0.55)
    save("wish", mix(*[(i * 0.09, pluck(note(12 + PENTA[i % 5] + 12 * (i // 5)), 1.5)) for i in range(8)], (0.7, bell(note(36), 2.0, 0.8) * 0.5)), 0.7)
    save("gong", gong(), 0.7)
    save("plant", mix((0, pluck(note(19), 0.6)), (0.08, pluck(note(24), 0.7))), 0.5)
    x = t(0.25)
    save("error", np.sin(2 * np.pi * 160 * x) * env(len(x), 0.002, 0.07), 0.4)
    save("chime", mix(*[(i * 0.12, bell(note(31 + s), 1.2, 0.5)) for i, s in enumerate([0, 4, 7])]), 0.55)
    save("splash", splash(), 0.4)
    save("soft", lowpass(pluck(note(7), 0.5), 0.2), 0.4)


def music():
    # boucle lente : koto pentatonique, nappe douce, eau qui coule
    bpm = 72
    beat = 60.0 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    out = np.zeros(n)
    roots = [0, -3, 2, -5]
    for bar in range(bars):
        r = roots[(bar // 2) % len(roots)]
        b0 = bar * 4 * beat
        # nappe
        pad_len = int(SR * beat * 4)
        x = np.arange(pad_len) / SR
        pad = sum(np.sin(2 * np.pi * note(r + s - 12) * x) for s in [0, 7, 12]) * 0.05
        pad *= np.minimum(1.0, x / 0.8) * np.minimum(1.0, (pad_len / SR - x) / 0.8)
        st = int(b0 * SR)
        out[st:st + pad_len] += pad[:max(0, n - st)]
        # koto
        for e in range(8):
            if rng.random() < 0.45:
                deg = PENTA[rng.integers(0, 5)] + 12 * rng.integers(1, 3)
                k = pluck(note(r + deg), 1.8) * 0.28
                s2 = int((b0 + e * beat / 2) * SR)
                out[s2:s2 + len(k)] += k[:max(0, n - s2)]
    water = lowpass(rng.uniform(-1, 1, n), 0.03) * 0.25
    out += water
    left = out + np.roll(out, int(SR * 0.013)) * 0.3
    right = out + np.roll(out, int(SR * 0.021)) * 0.3
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.45, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
