"""Tama's sounds: soft, rounded chiptune beeps (like an old handheld, but gentle on the ears).

Square and triangle waves through a low-pass filter, with short fades so nothing clicks.
Writes 44.1 kHz mono WAV files into TamaApp/Sources/Sounds.  Run:  python3 TamaApp/tools/make_sounds.py
"""
import os, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Sources", "Sounds")
R = 44100


def note(n):
    """Frequency of MIDI note n."""
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(freq, dur, kind="square", vol=0.5, attack=0.004, release=0.04, slide=0.0):
    t = np.arange(int(R * dur)) / R
    f = freq * (1 + slide * t / max(dur, 1e-6))
    phase = 2 * np.pi * np.cumsum(f) / R
    if kind == "square":
        w = np.sign(np.sin(phase)) * 0.6
    elif kind == "pulse":
        w = np.where((phase / (2 * np.pi)) % 1 < 0.25, 1.0, -1.0) * 0.5
    elif kind == "tri":
        w = 2 / np.pi * np.arcsin(np.sin(phase))
    elif kind == "noise":
        w = np.random.default_rng(3).uniform(-1, 1, len(t)) * 0.5
    else:
        w = np.sin(phase)
    env = np.ones_like(t)
    a = max(1, int(R * attack)); r = max(1, int(R * release))
    env[:a] = np.linspace(0, 1, a)
    env[-r:] *= np.linspace(1, 0, r)
    return soften(w * env * vol)


def soften(x, cut=0.18):
    """A gentle one-pole low-pass, to take the harsh edge off square waves."""
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += cut * (v - acc)
        y[i] = acc
    return y


def seq(parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p)
        if gap:
            out.append(np.zeros(int(R * gap)))
    return np.concatenate(out)


def mix(*xs):
    n = max(len(x) for x in xs)
    y = np.zeros(n)
    for x in xs:
        y[:len(x)] += x
    return y


def write(name, x, vol=0.7):
    x = x / max(1e-6, np.max(np.abs(x))) * vol
    tail = np.zeros(int(R * 0.02))
    x = np.concatenate([x, tail])
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(data.tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    # a soft tick for buttons
    write("tap", tone(note(84), 0.035, "tri", release=0.03), 0.35)
    # munch munch
    write("eat", seq([tone(note(60), 0.06, "pulse"), tone(note(64), 0.06, "pulse"), tone(note(60), 0.06, "pulse")], gap=0.05), 0.5)
    # swish: a falling noise and a little sparkle
    write("clean", mix(tone(1, 0.28, "noise", release=0.2) * 0.4, seq([np.zeros(int(R * 0.18)), tone(note(88), 0.05, "tri"), tone(note(93), 0.08, "tri")])), 0.5)
    write("medicine", seq([tone(note(72), 0.05, "tri"), tone(note(67), 0.09, "tri")], gap=0.02), 0.45)
    write("light", tone(note(55), 0.05, "pulse", release=0.03), 0.4)
    write("scold", seq([tone(note(50), 0.09, "square"), tone(note(50), 0.12, "square")], gap=0.05), 0.5)
    write("nope", seq([tone(note(62), 0.07, "pulse"), tone(note(57), 0.1, "pulse")], gap=0.01), 0.4)
    write("pat", tone(note(79), 0.09, "tri", slide=0.15), 0.35)
    write("poop", tone(note(48), 0.14, "pulse", slide=-0.3), 0.4)
    # the classic three-beep call, softened
    write("call", seq([tone(note(81), 0.07, "square"), tone(note(81), 0.07, "square"), tone(note(81), 0.07, "square")], gap=0.06), 0.45)
    write("coin", seq([tone(note(83), 0.05, "square"), tone(note(88), 0.12, "square")]), 0.45)
    write("yes", seq([tone(note(76), 0.06, "tri"), tone(note(84), 0.1, "tri")]), 0.5)
    write("no", tone(note(52), 0.18, "tri", slide=-0.15), 0.5)
    # a little tune when something grows
    write("evolve", seq([tone(note(n), 0.09, "square") for n in (67, 71, 74, 79)] + [tone(note(83), 0.25, "square", release=0.15)], gap=0.015), 0.5)
    write("hatch", seq([tone(note(72), 0.06, "pulse"), tone(note(76), 0.06, "pulse"), tone(note(79), 0.16, "pulse", release=0.1)], gap=0.03), 0.5)
    write("win", seq([tone(note(n), 0.08, "square") for n in (72, 76, 79)] + [tone(note(84), 0.2, "square", release=0.12)]), 0.5)
    write("sad", seq([tone(note(n), 0.18, "tri", release=0.08) for n in (67, 64, 60)] + [tone(note(55), 0.4, "tri", release=0.3)], gap=0.03), 0.5)
    write("music", seq([tone(note(n), 0.14, "tri", release=0.08) for n in (79, 76, 72, 76, 79, 84, 79)], gap=0.02), 0.45)
    print("wrote sounds to", OUT)


if __name__ == "__main__":
    main()
