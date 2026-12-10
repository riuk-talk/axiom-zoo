#!/usr/bin/env python3
"""Synthétise les sons et la musique du Ciel des Lanternes (aucun fichier externe).

Ambiance : nuit, carillons lointains, flûte douce, nappe lente. Gamme pentatonique.
Usage : python3 games/sky-lanterns/tools/make_audio.py   (nécessite numpy et ffmpeg)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "zoo", "tools"))
import numpy as np
import make_audio as base

base.OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
t, env, bell, pluck, lowpass, mix, save, note = base.t, base.env, base.bell, base.pluck, base.lowpass, base.mix, base.save, base.note
SR = base.SR
rng = np.random.default_rng(11)
PENTA = [0, 2, 4, 7, 9]


def flute(f, d=1.5):
    x = t(d)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5 * x)
    s = np.sin(2 * np.pi * f * vib * x) + 0.25 * np.sin(4 * np.pi * f * vib * x) + 0.05 * rng.uniform(-1, 1, len(x))
    a = np.minimum(1, x / 0.25) * np.minimum(1, (d - x) / 0.5)
    return lowpass(s, 0.3) * a


def whoosh(d=1.2):
    n = int(SR * d)
    w = rng.uniform(-1, 1, n)
    k = np.linspace(0.01, 0.12, n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += k[i] * (w[i] - acc)
        out[i] = acc
    return out * np.sin(np.linspace(0, np.pi, n)) ** 2


def sfx():
    save("release", mix((0, whoosh(1.0) * 0.6), (0.05, pluck(note(19), 1.4)), (0.25, bell(note(31), 1.2, 0.4) * 0.4)), 0.55)
    save("dream", mix((0, bell(note(31), 1.6, 0.6)), (0.1, bell(note(36), 1.6, 0.6) * 0.6), (0.2, bell(note(43), 1.4, 0.5) * 0.4)), 0.5)
    save("land", mix((0, bell(note(24), 2.0, 0.9)), (0.0, bell(note(31), 1.8, 0.7) * 0.4)), 0.55)
    save("spirit", mix(*[(i * 0.14, bell(note(24 + PENTA[i % 5] + 12 * (i // 5)), 2.0, 0.7) * 0.7) for i in range(8)], (0.4, flute(note(19), 2.2) * 0.5)), 0.65)
    save("tick", bell(note(43), 0.12, 0.025), 0.3)
    save("soft", lowpass(pluck(note(12), 0.6), 0.2), 0.4)
    save("wind", whoosh(1.6), 0.35)
    save("hint", mix((0, flute(note(24), 0.9)), (0.3, flute(note(28), 1.0))), 0.45)
    save("page", lowpass(rng.uniform(-1, 1, int(SR * 0.25)), 0.2) * env(int(SR * 0.25), 0.01, 0.08), 0.3)


def music():
    bpm = 56
    beat = 60.0 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    out = np.zeros(n)
    roots = [0, -5, -3, -7]
    for bar in range(bars):
        r = roots[(bar // 4) % len(roots)]
        b0 = bar * 4 * beat
        pad_len = int(SR * beat * 4)
        x = np.arange(pad_len) / SR
        pad = sum(np.sin(2 * np.pi * note(r + s - 12) * x) for s in [0, 7, 16]) * 0.045
        pad *= np.minimum(1.0, x / 1.2) * np.minimum(1.0, (pad_len / SR - x) / 1.2)
        st = int(b0 * SR)
        out[st:st + pad_len] += pad[:max(0, n - st)]
        for e in range(4):
            if rng.random() < 0.5:
                deg = PENTA[rng.integers(0, 5)] + 12 * rng.integers(1, 3)
                k = bell(note(r + deg), 2.5, 1.0) * 0.12
                s2 = int((b0 + e * beat) * SR)
                out[s2:s2 + len(k)] += k[:max(0, n - s2)]
        if bar % 4 == 2:
            ph = [PENTA[rng.integers(0, 5)] + 24 for _ in range(3)]
            for j, dd in enumerate(ph):
                f = flute(note(r + dd), beat * 1.6) * 0.12
                s3 = int((b0 + j * beat * 1.3) * SR)
                out[s3:s3 + len(f)] += f[:max(0, n - s3)]
    out += lowpass(rng.uniform(-1, 1, n), 0.015) * 0.12
    left = out + np.roll(out, int(SR * 0.017)) * 0.35
    right = out + np.roll(out, int(SR * 0.029)) * 0.35
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.4, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
