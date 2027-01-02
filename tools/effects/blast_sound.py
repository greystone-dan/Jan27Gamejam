#!/usr/bin/env python3
"""Makes the sounds of a blast from nothing but numbers: the crack of the front, the body, a falling thump,
the roar coming back off concrete walls, and stones raining down. Our own code; needs numpy and ffmpeg.
    python3 tools/effects/blast_sound.py assets/audio/blast
"""
import subprocess, sys, wave
from pathlib import Path
import numpy as np

RATE = 44100


def band(x, low, high, soft=0.35):
    """Keep what lies between two pitches, with gentle edges (in octaves)."""
    f = np.fft.rfftfreq(len(x), 1 / RATE) + 1e-3
    up = 1 / (1 + np.exp(-np.log2(f / low) / soft * 3)) if low else 1.0
    down = 1 / (1 + np.exp(np.log2(f / high) / soft * 3)) if high else 1.0
    return np.fft.irfft(np.fft.rfft(x) * up * down, len(x))


def through(x, echo):
    n = len(x) + len(echo)
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(echo, n), n)[: len(x)]


def unit(x):
    return x / (np.abs(x).max() + 1e-9)


def hall(rng, seconds, dull):
    """The answer of a bare concrete room: a few hard slaps, then a thick tail that loses its top first."""
    n = int(RATE * seconds)
    t = np.arange(n) / RATE
    tail = sum(unit(band(rng.standard_normal(n), lo, hi)) * np.exp(-t / d) * g
               for lo, hi, d, g in [(40, 250, seconds * 0.30, 1.0), (250, 1200, seconds * 0.19, 0.6), (1200, 6000 * dull, seconds * 0.09, 0.3)])
    tail *= np.minimum(1.0, t / 0.03)
    for at, g in [(0.011, 0.7), (0.019, -0.5), (0.031, 0.55), (0.047, -0.4), (0.068, 0.3)]:
        tail[int(RATE * at * rng.uniform(0.9, 1.1))] += g * 3
    return tail


def blast(seed, big=1.0):
    rng = np.random.default_rng(seed)
    n = int(RATE * (2.6 * big))
    t = np.arange(n) / RATE
    white = rng.standard_normal(n)
    # The front: a jump up and a slower pull down the other way, over in a few thousandths of a second.
    front = np.where(t < 0.0045, 1 - 2 * t / 0.0045, 0) * 2.4
    crack = band(white, 1800, 14000) * np.exp(-t / 0.011) * 1.3 + band(white, 600, 5000) * np.exp(-t / 0.035) * 1.0
    body = band(white, 70, 700) * np.exp(-t / (0.13 * big)) * 3.2
    low = 27 + 62 * np.exp(-t / 0.06)
    thump = np.sin(2 * np.pi * np.cumsum(low) / RATE) * np.exp(-t / (0.26 * big)) * np.minimum(1, t / 0.002) * 1.7
    dry = np.tanh((front + crack + body + thump) * 1.5)
    # Air rushing out and back: a slow swell of deep noise.
    roar = band(rng.standard_normal(n), 30, 320) * np.exp(-t / (0.5 * big)) * np.minimum(1, t / 0.05) * 1.1
    wet = unit(through(dry, hall(rng, 1.9 * big, 0.9)))
    # Stones: short knocks, thick at first and then the last few, each with its own pitch.
    stones = np.zeros(n)
    for _ in range(int(70 * big)):
        at = 0.16 + rng.exponential(0.42)
        i = int(at * RATE)
        m = int(RATE * rng.uniform(0.012, 0.05))
        if i + m >= n:
            continue
        tt = np.arange(m) / RATE
        f = rng.uniform(300, 2600)
        knock = (np.sin(2 * np.pi * f * tt) * 0.5 + band(rng.standard_normal(m), f * 0.7, f * 3.0) * 1.2) * np.exp(-tt / (m / RATE / 5))
        stones[i:i + m] += knock * rng.uniform(0.15, 1.0) ** 2
    stones += band(rng.standard_normal(n), 900, 5000) * np.exp(-((t - 0.45) / 0.35) ** 2) * 0.05
    x = dry * 1.0 + wet * 0.55 + roar * 0.35 + unit(stones + through(stones, hall(rng, 0.9, 1.0)) * 0.2) * 0.13
    x = np.tanh(x * 1.25)
    return unit(x * np.minimum(1, (n - np.arange(n)) / (RATE * 0.4))) * 0.94


def main():
    out = Path(sys.argv[1])
    out.parent.mkdir(parents=True, exist_ok=True)
    for i, (seed, big) in enumerate([(3, 1.0), (11, 1.05), (29, 0.95)]):
        x = blast(seed, big)
        raw = out.parent / f"{out.name}{i}.wav"
        with wave.open(str(raw), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        ogg = raw.with_suffix(".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-c:a", "libvorbis", "-q:a", "4", str(ogg)], check=True)
        raw.unlink()
        print(ogg, ogg.stat().st_size // 1024, "KB", round(len(x) / RATE, 2), "s, loudness", round(20 * np.log10(np.sqrt(np.mean(x[:RATE // 2] ** 2))), 1), "dB")


main()
