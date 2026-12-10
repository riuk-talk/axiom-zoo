#!/usr/bin/env python3
"""Synthétise les sons et la musique de la Bataille des Petits Dragons (aucun fichier externe).

Explosions, pétards, cris aigus de dragons, gong ; musique entraînante pentatonique (tambours, flûte, cordes pincées).
Usage : python3 games/dragons/tools/make_audio.py   (nécessite numpy et ffmpeg)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "zoo", "tools"))
import numpy as np
import make_audio as base

base.OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
t, env, bell, pluck, lowpass, mix, save, note = base.t, base.env, base.bell, base.pluck, base.lowpass, base.mix, base.save, base.note
SR = base.SR
rng = np.random.default_rng(5)
PENTA = [0, 2, 4, 7, 9]


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def boom(d=1.2, k=0.06, low=55.0):
    n = int(SR * d)
    x = t(d)
    s = lowpass(noise(d), k) * 3.0 * np.exp(-x / (d * 0.28))
    s += np.sin(2 * np.pi * low * x * (1 - 0.4 * x)) * np.exp(-x / (d * 0.25)) * 0.9
    s += noise(d) * np.exp(-x / 0.03) * 0.5
    return s * env(n, 0.001, d * 0.5)


def squeak(f0=900.0, d=0.22):
    x = t(d)
    f = f0 * (1 + 0.5 * np.sin(np.pi * x / d)) * (1 + 0.04 * np.sin(2 * np.pi * 30 * x))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + 0.3 * np.sin(2 * ph)) * env(len(x), 0.01, d * 0.4)


def drum(f=90.0, d=0.35):
    x = t(d)
    return np.sin(2 * np.pi * f * x * (1 - 0.5 * x)) * np.exp(-x / 0.09) + lowpass(noise(d), 0.3) * np.exp(-x / 0.02) * 0.4


def gong(f=98.0, d=3.0):
    x = t(d)
    parts = [(1.0, 1.0), (1.47, 0.6), (2.09, 0.45), (2.56, 0.3), (3.3, 0.2)]
    return sum(a * np.sin(2 * np.pi * f * m * x + 3 * np.sin(2 * np.pi * 0.7 * x)) * np.exp(-x / (1.4 / m ** 0.5)) for m, a in parts) * env(len(x), 0.003, 10)


def whoosh(d=0.5, k0=0.02, k1=0.2):
    n = int(SR * d)
    w = noise(d)
    k = np.linspace(k0, k1, n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += k[i] * (w[i] - acc)
        out[i] = acc
    return out * np.sin(np.linspace(0, np.pi, n)) ** 2 * 3.0


def flute(f, d=0.5):
    x = t(d)
    vib = 1 + 0.008 * np.sin(2 * np.pi * 6 * x)
    s = np.sin(2 * np.pi * f * vib * x) + 0.2 * np.sin(4 * np.pi * f * vib * x)
    return s * np.minimum(1, x / 0.04) * np.minimum(1, (d - x) / 0.08)


def sfx():
    save("turn", mix((0, bell(note(31), 0.6, 0.2)), (0.08, bell(note(38), 0.7, 0.25))), 0.5)
    x = t(0.06)
    save("step", lowpass(noise(0.06), 0.15) * env(len(x), 0.002, 0.02), 0.25)
    save("jump", squeak(700, 0.18), 0.4)
    save("squeak", squeak(1000, 0.25), 0.45)
    save("puff", mix((0, lowpass(noise(0.6), 0.05) * np.exp(-t(0.6) / 0.15) * 2), (0.05, squeak(1400, 0.15) * 0.4)), 0.5)
    sp = lowpass(noise(0.6), 0.2) * np.exp(-t(0.6) / 0.12)
    save("splash", mix((0, sp), (0.05, np.sin(2 * np.pi * (900 - 1200 * t(0.25)) * t(0.25)) * env(int(SR * 0.25), 0.001, 0.06) * 0.4)), 0.5)
    save("launch", mix((0, whoosh(0.5, 0.05, 0.3)), (0, lowpass(noise(0.12), 0.4) * np.exp(-t(0.12) / 0.03))), 0.5)
    save("whoosh", whoosh(0.35, 0.05, 0.35), 0.4)
    save("kite", mix(*[(i * 0.1, flute(note(24 + PENTA[i]), 0.25)) for i in range(4)]), 0.4)
    save("gong", gong(), 0.75)
    save("boom", boom(0.9, 0.08, 70), 0.75)
    save("bigboom", boom(1.8, 0.04, 45), 0.85)
    save("fire", whoosh(1.4, 0.15, 0.4) * (1 + 0.3 * np.sin(2 * np.pi * 14 * t(1.4))), 0.4)
    save("bounce", np.sin(2 * np.pi * (300 + 200 * t(0.1)) * t(0.1)) * env(int(SR * 0.1), 0.001, 0.03), 0.35)
    save("click", bell(note(40), 0.08, 0.02), 0.25)
    save("win", mix(*[(i * 0.12, pluck(note(12 + PENTA[i % 5] + 12 * (i // 5)), 1.0)) for i in range(9)], (1.0, gong(130, 2.0) * 0.5)), 0.7)
    save("lose", mix(*[(i * 0.25, flute(note(19 - [0, 2, 5, 7][i]), 0.4)) for i in range(4)]), 0.5)


def music():
    bpm = 108
    beat = 60.0 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    out = np.zeros(n)
    roots = [0, 0, -3, 2]
    mel = [0, 2, 4, 7, 9, 7, 4, 2]
    for bar in range(bars):
        r = roots[(bar // 2) % 4]
        b0 = bar * 4 * beat
        for e in range(4):
            dk = drum(85 if e % 2 == 0 else 120, 0.3) * (0.55 if e % 2 == 0 else 0.35)
            s = int((b0 + e * beat) * SR)
            out[s:s + len(dk)] += dk[:max(0, n - s)]
        for e in range(8):
            if rng.random() < 0.7:
                deg = PENTA[rng.integers(0, 5)] + 12
                k = pluck(note(r + deg), 0.6) * 0.22
                s = int((b0 + e * beat / 2) * SR)
                out[s:s + len(k)] += k[:max(0, n - s)]
        if bar % 2 == 0:
            for j in range(4):
                f = flute(note(r + 24 + mel[(bar + j) % 8]), beat * 0.95) * 0.13
                s = int((b0 + j * beat) * SR)
                out[s:s + len(f)] += f[:max(0, n - s)]
        bass = np.sin(2 * np.pi * note(r - 12) * t(beat * 4)) * env(int(SR * beat * 4), 0.02, beat * 1.5) * 0.18
        s = int(b0 * SR)
        out[s:s + len(bass)] += bass[:max(0, n - s)]
    left = out + np.roll(out, int(SR * 0.011)) * 0.25
    right = out + np.roll(out, int(SR * 0.019)) * 0.25
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.45, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
