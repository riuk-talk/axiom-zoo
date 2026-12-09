#!/usr/bin/env python3
"""Synthétise les sons et la musique du Manoir des Lanternes (aucun fichier externe, aucun coût).

Usage : python3 tools/make_audio.py      (nécessite numpy et ffmpeg)
Sortie : audio/*.ogg
"""
import os, subprocess, tempfile, wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio")
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.005, r=0.3):
    x = np.arange(n) / SR
    e = np.minimum(1.0, x / max(a, 1e-4)) * np.exp(-x / max(r, 1e-4))
    return e


def bell(f, d=1.2, r=0.4, bright=1.0):
    x = t(d)
    partials = [(1, 1.0), (2.0, 0.5 * bright), (3.01, 0.25 * bright), (4.2, 0.12 * bright), (5.43, 0.06 * bright)]
    s = sum(a * np.sin(2 * np.pi * f * m * x) * np.exp(-x / (r / (1 + m * 0.3))) for m, a in partials)
    return s * env(len(x), 0.002, 10)


def pluck(f, d=1.6):
    # harpe douce : Karplus-Strong
    n = int(SR * d)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    buf = np.convolve(buf, np.ones(4) / 4, mode="same")
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = 0.5 * (buf[i % p] + buf[(i + 1) % p]) * 0.996
    return out * env(n, 0.003, 1.2)


def lowpass(x, k=0.08):
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def mix(*parts):
    n = max(len(p[1]) + int(p[0] * SR) for p in parts)
    out = np.zeros(n)
    for start, sig in parts:
        i = int(start * SR)
        out[i:i + len(sig)] += sig
    return out


def save(name, x, peak=0.8, stereo=False):
    os.makedirs(OUT, exist_ok=True)
    x = norm(x, peak)
    data = np.int16(np.clip(x, -1, 1) * 32767)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        path = f.name
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(path)
    print("audio/" + name + ".ogg")


def note(n):  # n demi-tons au-dessus du la 220
    return 220.0 * 2 ** (n / 12)


def sfx():
    noise = rng.uniform(-1, 1, int(SR * 0.04))
    save("tap", lowpass(noise, 0.25) * env(len(noise), 0.001, 0.01), 0.4)
    x = t(0.12)
    f = 420 + 700 * (x / 0.12)
    save("spawn", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(x), 0.002, 0.04), 0.55)
    save("merge", mix((0, bell(note(15), 0.9, 0.35)), (0.05, bell(note(22), 0.8, 0.3) * 0.6)), 0.7)
    save("deliver", mix((0, bell(note(19), 0.6, 0.15)), (0.07, bell(note(24), 0.6, 0.15)), (0.14, bell(note(28), 0.9, 0.25))), 0.7)
    save("star", mix(*[(i * 0.06, bell(note(24 + s), 0.7, 0.2, 0.6) * (0.9 - i * 0.1)) for i, s in enumerate([0, 4, 7, 12, 16])]), 0.6)
    save("task", mix(*[(i * 0.09, bell(note(12 + s), 1.6, 0.6, 0.8)) for i, s in enumerate([0, 7, 12, 16, 19, 24])]), 0.7)
    low = np.sin(2 * np.pi * note(-12) * t(3)) * env(int(SR * 3), 0.02, 1.2)
    save("lantern", mix((0, low * 0.6), (0, bell(note(7), 3, 1.4)), (0.12, bell(note(14), 3, 1.2)), (0.24, bell(note(19), 3, 1.0)),
                        (0.36, bell(note(26), 3, 0.9) * 0.7)), 0.8)
    x = t(0.18)
    save("error", np.sin(2 * np.pi * 140 * x) * env(len(x), 0.002, 0.05), 0.45)
    noise = rng.uniform(-1, 1, int(SR * 0.12))
    save("page", lowpass(noise, 0.05) * env(len(noise), 0.03, 0.04), 0.35)
    save("unlock", mix((0, bell(note(12), 1.2, 0.5)), (0.12, bell(note(19), 1.2, 0.5)), (0.24, bell(note(24), 1.6, 0.7))), 0.7)


def music():
    # boucle de 64 s, ré majeur pentatonique : nappes + harpe + ressac
    bpm = 60
    beat = 60 / bpm
    bars = 16
    dur = bars * 4 * beat
    n = int(SR * dur)
    out = np.zeros(n)
    chords = [[5, 9, 12, 16], [2, 5, 9, 14], [-2, 2, 5, 9], [0, 4, 7, 11]]  # Dmaj7 Bm7 Gmaj7 A
    x = t(4 * beat * 2)
    for b in range(0, bars, 2):
        ch = chords[(b // 2) % 4]
        start = int(b * 4 * beat * SR)
        pad = np.zeros(len(x))
        for s in ch:
            f = note(s - 12)
            pad += np.sin(2 * np.pi * f * x) + 0.3 * np.sin(2 * np.pi * f * 2.003 * x)
        shape = np.sin(np.pi * np.arange(len(x)) / len(x)) ** 0.8
        seg = pad * shape * 0.12
        end = min(n, start + len(seg))
        out[start:end] += seg[:end - start]
        if start + len(seg) > n:
            out[:start + len(seg) - n] += seg[end - start:]
    scale = [5, 7, 9, 12, 14, 17, 19, 21, 24]
    for i in range(bars * 4 * 2):
        if rng.random() < 0.55:
            ch = chords[(i // 16) % 4]
            s = rng.choice(scale) if rng.random() < 0.5 else ch[rng.integers(0, 4)] + 12
            p = pluck(note(s), 2.5) * (0.22 + 0.1 * rng.random())
            st = int(i * beat / 2 * SR)
            end = min(n, st + len(p))
            out[st:end] += p[:end - st]
            if st + len(p) > n:
                out[:st + len(p) - n] += p[end - st:]
    sea = lowpass(rng.uniform(-1, 1, n), 0.02)
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * np.arange(n) / SR / 8.0)
    out += sea * lfo * 0.35
    left = out + np.roll(out, int(SR * 0.012)) * 0.3
    right = out + np.roll(out, int(SR * 0.019)) * 0.3
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.5, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
