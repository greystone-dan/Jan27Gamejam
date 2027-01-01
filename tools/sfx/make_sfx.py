"""Makes placeholder sound effects from code. Usage: python3 make_sfx.py OUT_DIR

Every sound here is synthesised, so there is no licence to track.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
rng = np.random.default_rng(27)


def t(sec):
    return np.arange(int(RATE * sec)) / RATE


def noise(sec):
    return rng.uniform(-1, 1, int(RATE * sec))


def sweep(f0, f1, sec):
    f = f0 * (f1 / f0) ** (t(sec) / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def decay(sec, k):
    return np.exp(-k * t(sec))


def band(x, lo, hi):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    gain = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(spec * gain, len(x))


def mix(*parts):
    out = np.zeros(max(len(p) for p in parts))
    for p in parts:
        out[: len(p)] += p
    return out


def at(sec, x):
    return np.concatenate([np.zeros(int(RATE * sec)), x])


def shot():
    crack = band(noise(0.12), 1200, 9000) * decay(0.12, 45)
    body = sweep(220, 55, 0.18) * decay(0.18, 22)
    zap = np.sign(sweep(1400, 180, 0.09)) * decay(0.09, 40) * 0.25
    return np.tanh(2.2 * mix(crack * 1.4, body, zap))


def hit_metal():
    ring = sum(np.sin(2 * np.pi * f * t(0.35)) * decay(0.35, k)
               for f, k in [(523, 14), (1307, 18), (2093, 24), (3371, 30)])
    return mix(ring * 0.3, band(noise(0.04), 2000, 10000) * decay(0.04, 90))


def hit_flesh():
    thud = sweep(160, 60, 0.14) * decay(0.14, 28)
    wet = band(noise(0.22), 250, 1800) * decay(0.22, 18)
    wet *= 0.6 + 0.4 * np.sin(2 * np.pi * 31 * t(0.22))
    return np.tanh(2 * mix(thud, wet * 1.6))


def creature():
    sec = 0.9
    wobble = 1 + 0.18 * np.sin(2 * np.pi * 9 * t(sec)) + 0.08 * np.sin(2 * np.pi * 23 * t(sec))
    f = 190 * (60 / 190) ** (t(sec) / sec) * wobble
    voice = np.tanh(5 * np.sin(2 * np.pi * np.cumsum(f) / RATE))
    breath = band(noise(sec), 400, 2500)
    env = np.minimum(t(sec) * 25, 1) * decay(sec, 3.5)
    return band((voice + breath) * env, 90, 2600)


def explosion():
    sec = 1.1
    low = band(noise(sec), 30, 300) * decay(sec, 4) * 3
    crunch = band(noise(0.4), 600, 5000) * decay(0.4, 11)
    drop = sweep(110, 28, 0.7) * decay(0.7, 5)
    debris = [at(s, band(noise(0.05), 1500, 7000) * decay(0.05, 70) * 0.5)
              for s in (0.22, 0.31, 0.47, 0.66)]
    return np.tanh(1.6 * mix(low, crunch, drop, *debris))


def click():
    down = band(noise(0.02), 1500, 6000) * decay(0.02, 250)
    body = np.sin(2 * np.pi * 190 * t(0.06)) * decay(0.06, 70)
    up = band(noise(0.015), 2500, 8000) * decay(0.015, 300) * 0.5
    return mix(down * 2, body, at(0.085, up))


def upgrade():
    notes = [at(i * 0.09, np.sign(np.sin(2 * np.pi * f * t(0.16))) * decay(0.16, 16) * 0.35)
             for i, f in enumerate([330, 440, 660, 880])]
    clunk = sweep(140, 45, 0.16) * decay(0.16, 25)
    return mix(clunk, *[at(0.12, n) for n in notes])


def alarm():
    beep = np.sign(np.sin(2 * np.pi * 740 * t(0.16))) * 0.4
    beep *= np.minimum(1, np.minimum(t(0.16), 0.16 - t(0.16)) * 200)
    return band(mix(beep, at(0.26, beep), at(0.52, beep)), 200, 5000)


def ambience():
    sec = 8.0  # every tone completes whole cycles, so it loops cleanly
    hum = sum(np.sin(2 * np.pi * f * t(sec)) * a
              for f, a in [(50, 0.5), (100, 0.22), (150, 0.08)])
    air = band(noise(sec), 100, 900) * 0.9
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * t(sec) / sec * 2)
    blips = [at(s, np.sin(2 * np.pi * f * t(0.05)) * decay(0.05, 60) * 0.18)
             for s, f in [(1.3, 1760), (1.42, 2217), (4.9, 1480), (6.6, 1760)]]
    return mix((hum + air) * swell, *blips)


SOUNDS = [shot, hit_metal, hit_flesh, creature, explosion, click, upgrade, alarm, ambience]


def save(path, x):
    x = x / np.max(np.abs(x)) * 0.89
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for make in SOUNDS:
        save(out / f"{make.__name__}.wav", make())
