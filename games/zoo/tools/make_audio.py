#!/usr/bin/env python3
"""Synthétise les sons et la musique du zoo (aucun fichier externe, aucun coût).

Usage : python3 tools/make_audio.py      (nécessite numpy et ffmpeg)
Sortie : audio/*.ogg
"""
import os, subprocess, tempfile, wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio")
rng = np.random.default_rng(11)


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


def marimba(f, d=0.9):
    x = t(d)
    s = np.sin(2 * np.pi * f * x) + 0.35 * np.sin(2 * np.pi * f * 4.0 * x) * np.exp(-x / 0.05)
    return s * env(len(x), 0.002, 0.25)


def sfx():
    noise = rng.uniform(-1, 1, int(SR * 0.035))
    save("tap", mix((0, marimba(note(19), 0.15) * 0.5), (0, lowpass(noise, 0.3) * env(len(noise), 0.001, 0.008))), 0.4)
    x = t(0.22)
    thump = np.sin(2 * np.pi * (180 - 300 * x) * x) * env(len(x), 0.002, 0.06)
    save("place", mix((0, thump), (0.03, marimba(note(12), 0.5) * 0.6), (0.09, marimba(note(19), 0.5) * 0.5)), 0.7)
    save("coin", mix((0, bell(note(31), 0.5, 0.12)), (0.06, bell(note(36), 0.7, 0.2))), 0.6)
    save("level", mix(*[(i * 0.08, marimba(note(12 + s), 0.9)) for i, s in enumerate([0, 4, 7, 12, 16, 19, 24])]), 0.7)
    x = t(0.2)
    save("error", np.sin(2 * np.pi * 150 * x) * env(len(x), 0.002, 0.06), 0.45)
    save("feed", mix(*[(i * 0.07, marimba(note(s), 0.4) * 0.8) for i, s in enumerate([7, 12, 9, 14])]), 0.6)
    save("baby", mix((0, bell(note(24), 1.2, 0.4)), (0.1, bell(note(28), 1.2, 0.4)), (0.2, bell(note(31), 1.4, 0.5)), (0.3, bell(note(36), 1.6, 0.6) * 0.7)), 0.7)
    save("quest", mix(*[(i * 0.1, marimba(note(12 + s), 1.0)) for i, s in enumerate([0, 7, 12, 16, 19])], (0.5, bell(note(36), 1.5, 0.5) * 0.5)), 0.7)


def music():
    # balade gaie : marimba, basse, petits oiseaux ; 32 mesures en boucle
    bpm = 104
    beat = 60.0 / bpm
    bars = 16
    n = int(SR * beat * 4 * bars)
    out = np.zeros(n)
    chords = [[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7], [-3, 0, 4], [5, 9, 12], [7, 11, 14], [0, 4, 7]]
    melody_scale = [12, 14, 16, 19, 21, 24]
    for bar in range(bars):
        ch = chords[bar % len(chords)]
        b0 = bar * 4 * beat
        for q in range(4):
            st = int((b0 + q * beat) * SR)
            bass = np.sin(2 * np.pi * note(ch[0] - 12) * t(beat * 0.9)) * env(int(SR * beat * 0.9), 0.005, 0.25) * 0.5
            out[st:st + len(bass)] += bass[:max(0, n - st)]
            for j, s in enumerate(ch):
                c = marimba(note(s + 12), 0.4) * 0.12
                s2 = st + int(SR * beat * 0.5)
                out[s2:s2 + len(c)] += c[:max(0, n - s2)]
        for e in range(8):
            if rng.random() < 0.6:
                s = rng.choice(melody_scale) if rng.random() < 0.6 else ch[rng.integers(0, 3)] + 12
                m = marimba(note(s), 0.6) * 0.3
                st = int((b0 + e * beat / 2) * SR)
                out[st:st + len(m)] += m[:max(0, n - st)]
    for _ in range(14):
        st = int(rng.uniform(0, n - SR))
        f0 = rng.uniform(2600, 3600)
        x = t(0.09)
        for r in range(rng.integers(2, 4)):
            chirp = np.sin(2 * np.pi * np.cumsum(f0 + 900 * np.sin(x * 60)) / SR) * env(len(x), 0.005, 0.03) * 0.05
            s2 = st + int(r * 0.12 * SR)
            out[s2:s2 + len(chirp)] += chirp[:max(0, n - s2)]
    left = out + np.roll(out, int(SR * 0.011)) * 0.25
    right = out + np.roll(out, int(SR * 0.017)) * 0.25
    st = np.empty(n * 2)
    st[0::2] = left
    st[1::2] = right
    save("music", st, 0.5, stereo=True)


if __name__ == "__main__":
    sfx()
    music()
