#!/usr/bin/env python3
"""Synthétise les sons et la musique de la Procession des Moines (aucun fichier externe).

Bois, cloches de temple, gong, tambour taiko ; musique de procession légère et pentatonique.
Usage : python3 games/procession/tools/make_audio.py   (nécessite numpy et ffmpeg)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "zoo", "tools"))
import numpy as np
import make_audio as base

base.OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
t, env, bell, pluck, lowpass, mix, save, note = base.t, base.env, base.bell, base.pluck, base.lowpass, base.mix, base.save, base.note
marimba = base.marimba
SR = base.SR
rng = np.random.default_rng(9)
PENTA = [0, 2, 4, 7, 9]


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def wood(f=800.0, d=0.08):
    x = t(d)
    return np.sin(2 * np.pi * f * x) * np.exp(-x / 0.015)


def taiko(f=70.0, d=0.6):
    x = t(d)
    return np.sin(2 * np.pi * f * x * (1 - 0.3 * x)) * np.exp(-x / 0.18) + lowpass(noise(d), 0.2) * np.exp(-x / 0.03) * 0.5


def gong(f=110.0, d=2.5):
    x = t(d)
    parts = [(1.0, 1.0), (1.47, 0.6), (2.09, 0.45), (2.56, 0.3)]
    return sum(a * np.sin(2 * np.pi * f * m * x + 3 * np.sin(2 * np.pi * 0.7 * x)) * np.exp(-x / (1.2 / m ** 0.5)) for m, a in parts) * env(len(x), 0.003, 10)


def sfx():
    save("gate", mix((0, wood(300, 0.2)), (0.1, bell(note(24), 1.0, 0.4))), 0.5)
    save("step", wood(1400, 0.04), 0.2)
    save("land", wood(500, 0.06), 0.3)
    save("saved", mix((0, bell(note(36), 0.6, 0.2)), (0.06, bell(note(43), 0.7, 0.25))), 0.4)
    save("sleep", mix((0, pluck(note(12), 0.6)), (0.15, pluck(note(7), 0.7))), 0.4)
    save("done", mix((0, wood(900)), (0.08, wood(1200))), 0.35)
    save("build", wood(650, 0.1), 0.35)
    save("clank", mix((0, bell(note(40), 0.3, 0.06)), (0, wood(2000, 0.05))), 0.4)
    save("dig", lowpass(noise(0.12), 0.25) * env(int(SR * 0.12), 0.002, 0.04), 0.3)
    save("splash", lowpass(noise(0.5), 0.2) * np.exp(-t(0.5) / 0.1), 0.4)
    save("puff", mix((0, lowpass(noise(0.4), 0.06) * np.exp(-t(0.4) / 0.1) * 2), (0.02, bell(note(48), 0.4, 0.1) * 0.3)), 0.4)
    save("win", mix(*[(i * 0.11, marimba(note(12 + PENTA[i % 5] + 12 * (i // 5)))) for i in range(8)], (0.9, gong(165, 2.0) * 0.4)), 0.65)
    save("lose", mix(*[(i * 0.2, marimba(note(12 - [0, 3, 5, 7][i]))) for i in range(4)]), 0.5)
    save("gong", gong(), 0.6)
    save("drum", mix(*[(i * 0.5, taiko(70 + (i % 2) * 15)) for i in range(8)]), 0.6)
    save("assign", mix((0, wood(1000)), (0.04, bell(note(31), 0.3, 0.08) * 0.5)), 0.35)
    save("nope", wood(250, 0.1), 0.3)
    save("click", wood(1600, 0.03), 0.2)


def music():
    bpm = 92
    beat = 60.0 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    out = np.zeros(n)
    roots = [0, -3, 2, -5]
    for bar in range(bars):
        r = roots[(bar // 4) % 4]
        b0 = bar * 4 * beat
        for e in range(4):
            k = wood(1100 if e % 2 else 800, 0.06) * 0.25
            s = int((b0 + e * beat) * SR)
            out[s:s + len(k)] += k[:max(0, n - s)]
        if bar % 2 == 0:
            k = taiko(65, 0.5) * 0.35
            s = int(b0 * SR)
            out[s:s + len(k)] += k[:max(0, n - s)]
        for e in range(8):
            if rng.random() < 0.55:
                deg = PENTA[rng.integers(0, 5)] + 12 * rng.integers(1, 3)
                k = marimba(note(r + deg)) * 0.22
                s = int((b0 + e * beat / 2) * SR)
                out[s:s + len(k)] += k[:max(0, n - s)]
        pad = np.sin(2 * np.pi * note(r - 12) * t(beat * 4)) * env(int(SR * beat * 4), 0.3, beat * 2) * 0.08
        s = int(b0 * SR)
        out[s:s + len(pad)] += pad[:max(0, n - s)]
    left = out + np.roll(out, int(SR * 0.013)) * 0.3
    right = out + np.roll(out, int(SR * 0.021)) * 0.3
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.42, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
