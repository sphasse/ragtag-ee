"""Synthesize the space whale calls (original audio, no samples).

    python tools/make_whale_sounds.py     # writes ee/ragtag/CustomObjects/whale/song_N.wav

Needs numpy. Mono 16-bit WAV.
"""
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "ee" / "ragtag" / "CustomObjects" / "whale"
RATE = 44100
rng = np.random.default_rng(11)


def moan(seconds, pitches, vibrato=4.5, depth=0.012):
    """One note gliding through `pitches` (Hz, evenly spaced in time)."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    freq = np.exp(np.interp(t, np.linspace(0, seconds, len(pitches)), np.log(pitches)))
    freq *= 1 + depth * np.sin(2 * np.pi * vibrato * t) * np.clip(t / seconds * 2, 0, 1)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    tone = sum(a * np.sin(k * phase) for k, a in ((1, 1.0), (2, 0.45), (3, 0.22), (4, 0.08)))
    env = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.7
    return tone * env


def reverb(x, tail=2.5):
    """Long, dark echo: convolve with decaying low-passed noise."""
    n = int(tail * RATE)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / RATE * 2.6)
    ir = np.convolve(ir, np.ones(12) / 12, mode="same")
    size = 1 << int(np.ceil(np.log2(len(x) + n)))
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x) + n]
    dry = np.pad(x, (0, n))
    return 0.6 * dry / np.abs(dry).max() + 0.7 * wet / np.abs(wet).max()


def song(notes):
    """notes: (start seconds, length, pitches)."""
    total = max(start + length for start, length, _ in notes)
    mix = np.zeros(int(total * RATE) + 1)
    for start, length, pitches in notes:
        part = moan(length, pitches)
        i = int(start * RATE)
        mix[i : i + len(part)] += part
    out = reverb(mix)
    return out / np.abs(out).max() * 0.9


SONGS = [
    [(0.0, 3.2, [140, 210, 190, 120]), (3.4, 2.6, [230, 340, 150])],
    [(0.0, 2.0, [320, 480, 420]), (1.8, 2.0, [300, 450, 390]), (4.0, 3.0, [180, 95, 110])],
    [(0.0, 4.5, [90, 130, 260, 240, 100])],
]

for number, notes in enumerate(SONGS, 1):
    data = (song(notes) * 32767).astype("<i2")
    with wave.open(str(OUT / f"song_{number}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print(f"song_{number}.wav {len(data) / RATE:.1f} s")
