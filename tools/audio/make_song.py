"""Sintetizza il brano della demo (originale, nessun campione esterno).

Uso:  blender --background --factory-startup --python tools/audio/make_song.py
Usa numpy e il modulo audio di Blender per comprimere in OGG.
"""
import os
import tempfile
import wave

import numpy as np

SR = 44100
BPM = 128.0
BEAT = 60.0 / BPM
BARS = 48
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio", "demo.ogg.bin")  # .bin: Godot lo copia cosi' com'e'
rng = np.random.default_rng(5)
N = int(SR * BEAT * 4 * BARS + SR * 2.5)
mix = np.zeros((N, 2))
duck = np.ones(N)


def at(beat):
    return int(round(beat * BEAT * SR))


def add(sig, beat, gain=1.0, pan=0.0, bus=None):
    bus = mix if bus is None else bus
    i = at(beat)
    if sig.ndim == 1:
        sig = np.stack([sig * np.cos((pan + 1) * np.pi / 4), sig * np.sin((pan + 1) * np.pi / 4)], 1) * 1.414
    n = min(len(sig), N - i)
    if n > 0:
        bus[i:i + n] += sig[:n] * gain


def band(sig, lo, hi):
    f = np.fft.rfft(sig, axis=0)
    fr = np.fft.rfftfreq(len(sig), 1 / SR)
    g = 1 / np.sqrt(1 + (np.maximum(fr, 1e-3) / hi) ** 6)
    if lo > 0:
        g = g * 1 / np.sqrt(1 + (lo / np.maximum(fr, 1e-3)) ** 6)
    return np.fft.irfft(f * (g[:, None] if sig.ndim == 2 else g), len(sig), axis=0)


def saw(freq, n, phase=0.0):
    p = (np.arange(n) * freq / SR + phase) % 1.0
    return 2 * p - 1


def note(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a, r):
    e = np.ones(n)
    na, nr = max(int(a * SR), 1), max(int(r * SR), 1)
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr) ** 1.5
    return e


def kick():
    t = np.arange(int(0.34 * SR)) / SR
    f = 46 + 150 * np.exp(-t * 34)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8.5)
    return np.tanh((s + 0.35 * np.exp(-t * 320) * rng.standard_normal(len(t))) * 1.7)


def clap():
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    e = np.exp(-t * 17)
    for d in (0.010, 0.021):
        e += 0.7 * np.exp(-np.abs(t - d) * 420)
    return band(rng.standard_normal(n) * e, 900, 7500) * 0.55


def hat(decay):
    n = int(0.16 * SR)
    return band(rng.standard_normal(n) * np.exp(-np.arange(n) / SR * decay), 7000, 16000)


def supersaw(m, beats, cutoff, a=0.01, r=0.12):
    n = int(beats * BEAT * SR)
    out = np.zeros((n, 2))
    for d in (-0.13, -0.075, -0.03, 0.0, 0.035, 0.08, 0.125):
        s = saw(note(m + d), n, rng.random())
        p = d / 0.13
        out[:, 0] += s * (0.5 - 0.4 * p)
        out[:, 1] += s * (0.5 + 0.4 * p)
    return band(out / 4.0, 90, cutoff) * env(n, a, r)[:, None]


def pluck(m, cutoff):
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    s = saw(note(m), n) * 0.6 + np.sign(saw(note(m) * 1.005, n)) * 0.35
    lo = band(s, 120, cutoff * 0.35)
    hi = band(s, 120, cutoff)
    return (lo * np.exp(-t * 7) + (hi - lo) * np.exp(-t * 19)) * env(n, 0.002, 0.05)


CHORDS = [[57, 60, 64, 71], [53, 57, 60, 67], [48, 55, 60, 64], [55, 59, 62, 69]]  # Am9 Fmaj9 C G
ROOTS = [33, 29, 36, 31]
ARP = [0, 2, 1, 3, 2, 1, 3, 2]
K, C, H, O = kick(), clap(), hat(48), hat(15)
music = np.zeros((N, 2))
wet = np.zeros((N, 2))


def drums(bar, k=True, c=True, h=True, o=True):
    for b in range(4):
        x = bar * 4 + b
        if k:
            add(K, x, 0.92)
            i = at(x)
            m = min(int(0.40 * SR), N - i)
            tt = np.arange(m) / SR
            duck[i:i + m] = np.minimum(duck[i:i + m], 0.18 + 0.82 * np.clip(tt / 0.30, 0, 1) ** 1.4)
        if c and b % 2 == 1:
            add(C, x, 0.80)
        if o:
            add(O, x + 0.5, 0.26, 0.15)
        if h:
            for q in range(4):
                add(H, x + q * 0.25, 0.12 + 0.07 * (q == 2), -0.2)


def chord(bar, cutoff, gain, beats=4.0):
    for m in CHORDS[bar % 4]:
        s = supersaw(m, beats, cutoff, 0.02, 0.2)
        add(s, bar * 4, gain, bus=music)
        add(s, bar * 4, gain * 0.35, bus=wet)


def stabs(bar, cutoff, gain):
    for st in (0, 0.75, 1.5, 2.5, 3.25):
        for m in CHORDS[bar % 4]:
            s = supersaw(m + 12, 0.5, cutoff, 0.004, 0.12)
            add(s, bar * 4 + st, gain, bus=music)
            add(s, bar * 4 + st, gain * 0.4, bus=wet)


def arp(bar, cutoff, gain, octave=12):
    ch = CHORDS[bar % 4]
    for i in range(16):
        s = pluck(ch[ARP[i % 8]] + octave + (12 if i % 8 == 6 else 0), cutoff)
        p = 0.55 * (-1) ** i
        add(s, bar * 4 + i * 0.25, gain, p, music)
        add(s, bar * 4 + i * 0.25, gain * 0.6, -p, wet)


def bass(bar, gain):
    f = note(ROOTS[bar % 4])
    for i in range(8):
        n = int(0.46 * BEAT * SR)
        s = np.tanh(band(saw(f, n) + 0.6 * saw(f * 1.004, n, 0.3), 30, 520) * 1.8)
        s += 0.7 * np.sin(2 * np.pi * f * np.arange(n) / SR)
        add(s * env(n, 0.004, 0.04), bar * 4 + i * 0.5, gain, bus=music)


def riser(bar, bars, gain):
    n = int(bars * 4 * BEAT * SR)
    t = np.linspace(0, 1, n)
    s = rng.standard_normal((n, 2))
    out = np.zeros_like(s)
    for k in range(10):
        c = 400 * 2 ** (k * 0.5)
        w = np.exp(-((t * 9 - k) ** 2) / 1.2)
        out += band(s, c * 0.7, c * 1.5) * w[:, None]
    add(out * (t ** 1.8)[:, None], bar * 4, gain)


def impact(bar, gain=0.6):
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    s = rng.standard_normal((n, 2)) * np.exp(-t * 2.6)[:, None]
    add(band(s, 40, 5200) * 0.5, bar * 4, gain)
    add(np.sin(2 * np.pi * np.cumsum(30 + 40 * np.exp(-t * 5)) / SR) * np.exp(-t * 2.2), bar * 4, gain)


def roll(bar):
    for i in range(32):
        step = 0.25 if i < 16 else 0.125
        x = i * 0.25 if i < 16 else 4 + (i - 16) * 0.125
        add(C, bar * 4 + x * 0.666, 0.10 + 0.018 * i)
        _ = step


# 0-8 intro, 8-16 salita, 16-24 drop, 24-32 pausa, 32-48 drop finale
for b in range(0, 8):
    chord(b, 500 + 90 * b, 0.13)
    if b >= 2:
        arp(b, 900 + 260 * b, 0.16)
for b in range(8, 16):
    chord(b, 1300 + 420 * (b - 8), 0.13)
    arp(b, 3000 + 500 * (b - 8), 0.19)
    if b < 14:
        drums(b, c=b >= 12, h=b >= 10, o=b >= 10)
        bass(b, 0.16)
riser(12, 4, 0.34)
roll(14)
impact(16)
for b in range(16, 24):
    drums(b)
    bass(b, 0.30)
    stabs(b, 6500, 0.13)
    if b >= 20:
        arp(b, 6500, 0.16)
impact(24, 0.45)
for b in range(24, 32):
    chord(b, 700 + 420 * (b - 24), 0.17)
    arp(b, 1200 + 600 * (b - 24), 0.17, 12 if b < 28 else 24)
    if 28 <= b < 31:
        drums(b, c=False, h=False, o=False)
riser(28, 4, 0.36)
roll(30)
impact(32, 0.7)
for b in range(32, 47):
    drums(b)
    bass(b, 0.31)
    stabs(b, 7500, 0.13)
    arp(b, 7500, 0.16, 12 if b % 8 < 4 else 24)
impact(47, 0.6)
chord(47, 2600, 0.14)

# Eco a tre ottavi e riverbero corto per lo spazio.
for k, g in ((1, 0.50), (2, 0.28), (3, 0.15)):
    d = at(0.75 * k)
    music[d:] += wet[:-d, ::(-1 if k % 2 else 1)] * g
ir_n = int(1.6 * SR)
ir = rng.standard_normal((ir_n, 2)) * np.exp(-np.arange(ir_n) / SR * 4.2)[:, None]
size = N + ir_n
rv = np.fft.irfft(np.fft.rfft(wet, size, axis=0) * np.fft.rfft(ir, size, axis=0), size, axis=0)[:N]
music += band(rv, 250, 7000) * 0.016
mix += music * duck[:, None]
mix = np.tanh(mix * 1.15 / np.percentile(np.abs(mix), 99.7))
mix[-int(1.5 * SR):] *= np.linspace(1, 0, int(1.5 * SR))[:, None]
mix *= 0.90 / np.abs(mix).max()

os.makedirs(os.path.dirname(OUT), exist_ok=True)
tmp = os.path.join(tempfile.mkdtemp(), "demo.wav")
with wave.open(tmp, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype("<i2").tobytes())
import aud

aud.Sound.file(tmp).write(OUT, SR, aud.CHANNELS_STEREO, aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 192000)
os.remove(tmp)
print("SONG seconds", round(N / SR, 2), "rms", round(float(np.sqrt((mix ** 2).mean())), 3), "bytes", os.path.getsize(OUT))
