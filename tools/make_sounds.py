"""Generate the WAVs (16-bit mono 44.1 kHz) into sounds/first_person_rolling and SNDINFO.txt, which names them.

whoosh   the roll starts: air past the ears, a noise band sweeping up and back down
thud     a ground roll's back meets the floor: a low body thump with a short scuff
grind    the Buzzsaw's blade meets the floor or a wall: a bright rasp chopped by the chain's teeth
strike   a strike out of a roll or a dash strike lands: a crack, a meaty smack and a deep boom, driven loud and soft-limited,
         since it plays in the same tic as PB's punch impact (player/cyborg/fist, plspnch1-5.ogg, peaks +6 to +7 dBFS)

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


def strike():
    dur = 0.45
    t = t_axis(dur)
    pitch = 44.0 + 90.0 * np.exp(-t / 0.03)
    boom = np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / 0.13)
    smack = lowpass(RNG.standard_normal(len(t)), 1100.0) * np.exp(-t / 0.035)
    crack = highpass(lowpass(RNG.standard_normal(len(t)), 4500.0), 1400.0) * np.exp(-t / 0.01)
    attack = np.clip(t / 0.002, 0.0, 1.0)
    x = (1.4 * boom + 2.2 * smack + 0.9 * crack) * attack
    x = np.tanh(5.0 * normalize(x, 1.0))
    return normalize(x, 0.97)


def tackle():
    dur = 0.38
    t = t_axis(dur)
    pitch = 48.0 + 60.0 * np.exp(-t / 0.04)
    body = np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / 0.1)
    smack = lowpass(RNG.standard_normal(len(t)), 900.0) * np.exp(-t / 0.03)
    attack = np.clip(t / 0.002, 0.0, 1.0)
    x = (1.6 * body + 2.0 * smack) * attack
    x = np.tanh(3.0 * normalize(x, 1.0))
    return normalize(x, 0.9)


def bump():
    dur = 0.22
    t = t_axis(dur)
    pitch = 70.0 + 40.0 * np.exp(-t / 0.03)
    body = np.sin(2.0 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / 0.05)
    knock = lowpass(RNG.standard_normal(len(t)), 1200.0) * np.exp(-t / 0.012)
    attack = np.clip(t / 0.002, 0.0, 1.0)
    return normalize((body + 1.8 * knock) * attack, 0.55)


def grind():
    """The Buzzsaw's blade on stone or metal: a bright rasp chopped by the chain's teeth, with a ringing edge."""
    dur = 0.2
    t = t_axis(dur)
    rasp = highpass(lowpass(RNG.standard_normal(len(t)), 7000.0), 1600.0)
    teeth = 0.55 + 0.45 * np.sign(np.sin(2.0 * np.pi * 95.0 * t))
    ring = sum(np.sin(2.0 * np.pi * f * t + RNG.uniform(0, 2 * np.pi)) * a for f, a in ((2350.0, 0.5), (3480.0, 0.35), (5150.0, 0.2)))
    env = np.clip(t / 0.004, 0.0, 1.0) * np.exp(-t / 0.09)
    x = (rasp * teeth + 0.6 * ring * np.abs(lowpass(RNG.standard_normal(len(t)), 300.0)) * 3.0) * env
    x = np.tanh(2.0 * normalize(x, 1.0))
    return normalize(x, 0.6)


SOUNDS = (("whoosh", whoosh), ("thud", thud), ("strike", strike), ("tackle", tackle), ("bump", bump), ("grind", grind))

# Gamepad rumble (UZDoom 5): a sound the player's pawn plays rumbles with its pattern, `$rumbledef NAME tics high low
# left-trigger right-trigger`. These lines come first: GZDoom 4.12 and UZDoom 4.14 drop the unknown command and read
# the next two words as a sound definition, so they must not swallow one of ours.
RUMBLES = (
    ("whoosh", 3, 0.08, 0.2),
    ("thud", 4, 0.2, 0.45),
    ("strike", 6, 0.55, 0.9),
    ("tackle", 7, 0.5, 1.0),
    ("bump", 3, 0.25, 0.4),
    ("grind", 3, 0.35, 0.15),
)


if __name__ == "__main__":
    for name, make in SOUNDS:
        write(name, make())
    with open(os.path.join(HERE, "..", "SNDINFO.txt"), "w", newline="\n") as f:
        f.write("// Generated by tools/make_sounds.py.\n")
        for name, tics, high, low in RUMBLES:
            f.write("$rumbledef FPROLL_%s %d %g %g 0 0\n" % (name.upper(), tics, high, low))
        for name, *_ in RUMBLES:
            f.write("$rumble fproll/%s FPROLL_%s\n" % (name, name.upper()))
        for name, _ in SOUNDS:
            f.write('fproll/%s "sounds/first_person_rolling/%s.wav"\n' % (name, name))
