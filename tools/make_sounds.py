"""Generate the WAVs SNDINFO.txt names (16-bit mono 44.1 kHz) into sounds/first_person_rolling.

whoosh   the roll starts: air past the ears, a noise band sweeping up and back down
thud     a ground roll's back meets the floor: a low body thump with a short scuff

Run: python tools/make_sounds.py [OUT_DIR]   (OUT_DIR defaults to this mod's sounds/first_person_rolling)
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "sounds", "first_person_rolling")
RNG = np.random.default_rng(20261219)


def t_axis(dur):
    return np.arange(int(dur * RATE)) / RATE


def lowpass(x, cutoff):
    """One-pole lowpass; cutoff in Hz, a number or one value a sample."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def normalize(x, peak):
    return x * (peak / max(1e-9, np.max(np.abs(x))))


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(x, -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    rms = np.sqrt(np.mean(x ** 2))
    print("%-8s %.2f s  peak %.2f  rms %.3f" % (name, len(x) / RATE, np.max(np.abs(x)), rms))


def whoosh():
    dur = 0.42
    t = t_axis(dur)
    u = t / dur
    band = 350.0 + 2600.0 * np.sin(np.pi * u) ** 1.5
    air = highpass(lowpass(RNG.standard_normal(len(t)), band), 180.0)
    swell = np.sin(np.pi * np.clip(u / 0.85, 0.0, 1.0)) ** 2
    return normalize(air * swell, 0.55)


def thud():
    dur = 0.32
    t = t_axis(dur)
    pitch = 52.0 + 38.0 * np.exp(-t / 0.05)
    body = np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / 0.07)
    knock = lowpass(RNG.standard_normal(len(t)), 700.0) * np.exp(-t / 0.018)
    scuff = highpass(RNG.standard_normal(len(t)), 1500.0) * np.exp(-t / 0.045) * 0.25
    attack = np.clip(t / 0.003, 0.0, 1.0)
    return normalize((body + 2.5 * knock + scuff) * attack, 0.8)


if __name__ == "__main__":
    write("whoosh", whoosh())
    write("thud", thud())
