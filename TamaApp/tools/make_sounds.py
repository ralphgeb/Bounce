"""Tama's sounds: chiptune, like an old handheld, but warm rather than shrill.

Voices: pulse waves (with a duty cycle that can sweep, the classic NES "wah"), a triangle for
bass and soft bells, and noise for drums and crunches. Notes get vibrato, an echo (a quieter copy
a beat later, the classic chip trick for space), quick arpeggios for chords, and a gentle low-pass
so nothing is harsh. Game sounds come in pitched sets (brick1…8, chain1…8) so combos climb a
scale. Three short music loops for the arcade, written to loop without a seam.

Writes 44.1 kHz mono WAV files into TamaApp/Sources/Sounds.  Run:  python3 TamaApp/tools/make_sounds.py
"""
import os, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Sources", "Sounds")
R = 44100
RNG = np.random.default_rng(7)


def note(n):
    """Frequency of MIDI note n."""
    return 440.0 * 2 ** ((n - 69) / 12)


def lowpass(x, k=6):
    """A gentle moving-average low-pass (k samples): takes the fizz off square waves."""
    if k <= 1:
        return x
    return np.convolve(x, np.ones(k) / k, mode="same")


def tone(freq, dur, kind="pulse", vol=0.5, attack=0.003, release=0.03, slide=0.0, vib=0.0,
         duty=0.25, sweep=0.0, decay=0.0, k=6):
    """One note. slide: pitch change over the note (0.5 = up half again). vib: vibrato depth in
    semitones (starts after 60 ms). sweep: duty change over the note. decay: exponential fade."""
    n = max(1, int(R * dur))
    t = np.arange(n) / R
    f = freq * (1 + slide * t / max(dur, 1e-6))
    if vib:
        ramp = np.clip((t - 0.06) / 0.08, 0, 1)
        f = f * 2 ** (vib * ramp * np.sin(2 * np.pi * 6.0 * t) / 12)
    phase = np.cumsum(f) / R
    frac = phase % 1
    if kind == "pulse":
        d = np.clip(duty + sweep * t / max(dur, 1e-6), 0.06, 0.94)
        w = np.where(frac < d, 1.0, -1.0) * 0.55
    elif kind == "square":
        w = np.where(frac < 0.5, 1.0, -1.0) * 0.5
    elif kind == "tri":
        w = 4 * np.abs(frac - 0.5) - 1
        # 4-bit steps, like the NES triangle channel.
        w = np.round(w * 8) / 8
    elif kind == "noise":
        # Chip noise: random levels held for a few samples (higher freq = shorter hold).
        hold = max(1, int(R / max(freq, 1)))
        w = np.repeat(RNG.uniform(-1, 1, n // hold + 1), hold)[:n] * 0.6
    else:
        w = np.sin(2 * np.pi * phase)
    env = np.ones(n)
    a = min(n, max(1, int(R * attack)))
    r = min(n, max(1, int(R * release)))
    env[:a] = np.linspace(0, 1, a)
    env[-r:] *= np.linspace(1, 0, r)
    if decay:
        env *= np.exp(-decay * t)
    return lowpass(w * env * vol, k)


def rest(dur):
    return np.zeros(int(R * dur))


def seq(parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p)
        if gap:
            out.append(rest(gap))
    return np.concatenate(out)


def mix(*xs):
    n = max(len(x) for x in xs)
    y = np.zeros(n)
    for x in xs:
        y[:len(x)] += x
    return y


def at(x, start):
    """x, starting `start` seconds in."""
    return np.concatenate([rest(start), x])


def echo(x, delay=0.09, fb=0.38, taps=3):
    """The chip echo: quieter copies of the sound, one after another."""
    d = int(R * delay)
    y = np.concatenate([x, np.zeros(d * taps)])
    for i in range(1, taps + 1):
        y[d * i:d * i + len(x)] += x * fb ** i
    return y


def arp(notes, dur, step=0.035, kind="pulse", vol=0.4, duty=0.125):
    """A quick arpeggio: the chord's notes in turn, the old way to play chords on one voice."""
    parts = []
    i = 0
    left = dur
    while left > 1e-4:
        d = min(step, left)
        parts.append(tone(note(notes[i % len(notes)]), d, kind, vol, attack=0.001, release=0.004, duty=duty))
        left -= d
        i += 1
    return np.concatenate(parts)


def kick(vol=0.9):
    return tone(note(45), 0.12, "tri", vol, attack=0.001, release=0.05, slide=-0.75, k=1)


def snare(vol=0.5):
    return mix(tone(3500, 0.11, "noise", vol, attack=0.001, release=0.08, decay=22, k=2),
               tone(note(57), 0.05, "tri", vol * 0.6, slide=-0.4, k=1))


def hat(vol=0.22, length=0.035):
    return tone(9000, length, "noise", vol, attack=0.001, release=0.02, decay=60, k=1)


def write(name, x, vol=0.7):
    peak = max(1e-6, np.max(np.abs(x)))
    x = x / peak * vol
    x = np.concatenate([x, rest(0.02)])
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(data.tobytes())


def write_loop(name, x, length, vol=0.6):
    """Folds anything past the loop's end (echo tails) back onto the start, so it loops cleanly."""
    n = int(R * length)
    y = np.zeros(n)
    for i in range(0, len(x), n):
        part = x[i:i + n]
        y[:len(part)] += part
    peak = max(1e-6, np.max(np.abs(y)))
    y = y / peak * vol
    data = (np.clip(y, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(data.tobytes())


# Pentatonic steps for climbing combos (C major pentatonic from C6).
PENTA = [72, 74, 76, 79, 81, 84, 86, 88, 91]


def song(bpm, bars, chords, lead, bass_style="eighths", drums="full", lead_kind="pulse", arp_vol=0.12,
         lead_vol=0.34, bass_vol=0.5):
    """A little chip song. chords: one triad (MIDI notes) per bar. lead: (beat, length in beats,
    note or None) across the whole loop."""
    beat = 60 / bpm
    length = bars * 4 * beat
    layers = []
    for b, ch in enumerate(chords):
        start = b * 4 * beat
        root = ch[0] - 24
        # Bass.
        if bass_style == "eighths":
            for i in range(8):
                n = root + (12 if i % 2 else 0)
                layers.append(at(tone(note(n), beat / 2 * 0.9, "tri", bass_vol, release=0.02, k=2), start + i * beat / 2))
        else:
            for i in range(2):
                layers.append(at(tone(note(root + (7 if i else 0)), beat * 1.9, "tri", bass_vol, release=0.15, k=2), start + i * 2 * beat))
        # The chord as an arpeggio, quietly underneath.
        if arp_vol:
            layers.append(at(arp([ch[0], ch[1], ch[2], ch[1] + 12], 4 * beat, step=beat / 6, vol=arp_vol), start))
        # Drums.
        for i in range(8):
            t0 = start + i * beat / 2
            if drums == "full":
                if i in (0, 4):
                    layers.append(at(kick(), t0))
                if i in (2, 6):
                    layers.append(at(snare(0.35), t0))
                layers.append(at(hat(0.12 if i % 2 else 0.07), t0))
            elif drums == "soft":
                if i == 0:
                    layers.append(at(kick(0.5), t0))
                if i % 2:
                    layers.append(at(hat(0.06), t0))
    for (bt, ln, n) in lead:
        if n is None:
            continue
        x = tone(note(n), ln * beat * 0.92, lead_kind, lead_vol, release=0.05, vib=0.25 if ln >= 1 else 0.0,
                 duty=0.25, sweep=0.15 if lead_kind == "pulse" else 0.0)
        layers.append(at(echo(x, delay=beat * 0.75, fb=0.3, taps=2), bt * beat))
    return mix(*layers), length


def melody(spec):
    """'C5:1 E5:0.5 -:0.5 …' into (beat, length, note) triples."""
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    out = []
    t = 0.0
    for tok in spec.split():
        pitch, ln = tok.split(":")
        ln = float(ln)
        if pitch == "-":
            out.append((t, ln, None))
        else:
            sharp = 1 if "#" in pitch else 0
            p = pitch.replace("#", "")
            n = 12 * (int(p[1:]) + 1) + names[p[0]] + sharp
            out.append((t, ln, n))
        t += ln
    return out


def main():
    os.makedirs(OUT, exist_ok=True)

    # --- The interface ---------------------------------------------------------------------
    write("tap", mix(tone(note(88), 0.03, "tri", 0.5, release=0.025, k=3),
                     tone(6000, 0.01, "noise", 0.15, release=0.008, k=2)), 0.32)
    write("select", echo(seq([tone(note(76), 0.04, "pulse", duty=0.125), tone(note(83), 0.07, "pulse", duty=0.125, release=0.05)]),
                         delay=0.07, fb=0.3, taps=2), 0.4)

    # --- The pet ---------------------------------------------------------------------------
    # Munching: three crunchy chews (noise and a low pulse) and a happy gulp up.
    chew = lambda n: mix(tone(2200, 0.05, "noise", 0.5, release=0.03, decay=30, k=3),
                         tone(note(n), 0.05, "pulse", 0.4, duty=0.5, sweep=-0.3))
    write("eat", seq([chew(55), rest(0.06), chew(57), rest(0.06), chew(55), rest(0.05),
                      tone(note(67), 0.12, "pulse", 0.45, slide=0.5, duty=0.125)]), 0.5)
    # Bubbles rising and a sparkle.
    bubbles = seq([tone(note(n), 0.035, "tri", 0.5, slide=0.4, k=3) for n in (72, 76, 74, 79, 77, 83, 81, 86)], gap=0.012)
    write("clean", mix(tone(5000, 0.35, "noise", 0.18, release=0.25, decay=6, k=8), bubbles,
                       at(echo(tone(note(96), 0.06, "pulse", 0.3, duty=0.125)), 0.36)), 0.5)
    write("medicine", seq([tone(note(60), 0.07, "tri", slide=0.3), tone(note(64), 0.07, "tri", slide=0.3),
                           echo(arp([79, 84, 88], 0.2, step=0.03, vol=0.4))]), 0.45)
    write("light", mix(tone(note(55), 0.05, "pulse", release=0.03, duty=0.5), tone(4000, 0.02, "noise", 0.2, k=2)), 0.4)
    write("scold", seq([tone(note(50), 0.09, "square", vib=0.6), tone(note(49), 0.14, "square", slide=-0.1)], gap=0.04), 0.5)
    write("nope", seq([tone(note(62), 0.06, "pulse", duty=0.5), tone(note(58), 0.1, "pulse", duty=0.5, slide=-0.08)], gap=0.01), 0.4)
    # Three little chirps for pats, picked at random: up, up-down, a trill.
    write("pat", echo(tone(note(79), 0.1, "pulse", 0.5, slide=0.25, duty=0.125, vib=0.3), 0.07, 0.25, 1), 0.36)
    write("pat2", echo(seq([tone(note(81), 0.06, "pulse", duty=0.125, slide=0.15), tone(note(77), 0.09, "pulse", duty=0.125, slide=-0.1)]), 0.07, 0.25, 1), 0.36)
    write("pat3", echo(seq([tone(note(n), 0.03, "tri") for n in (84, 86, 84, 88)]), 0.07, 0.25, 1), 0.36)
    write("poop", seq([tone(note(48), 0.1, "pulse", slide=-0.3, duty=0.5), tone(800, 0.06, "noise", 0.3, decay=30, k=6)]), 0.4)
    write("call", echo(seq([tone(note(81), 0.07, "square"), tone(note(81), 0.07, "square"), tone(note(85), 0.1, "square")], gap=0.05),
                       0.12, 0.3, 2), 0.45)
    write("coin", echo(seq([tone(note(83), 0.05, "square", k=3), tone(note(88), 0.16, "square", release=0.1, k=3)]), 0.08, 0.3, 2), 0.45)
    write("yes", echo(seq([tone(note(76), 0.05, "pulse", duty=0.125), tone(note(79), 0.05, "pulse", duty=0.125),
                           tone(note(84), 0.12, "pulse", duty=0.125, vib=0.3)]), 0.08, 0.3, 2), 0.5)
    write("no", seq([tone(note(55), 0.09, "pulse", duty=0.5), tone(note(50), 0.22, "pulse", duty=0.5, slide=-0.12, vib=0.5)], gap=0.02), 0.5)

    # Fanfares: two voices (melody and a lower harmony), a bass and a shimmer.
    def fanfare(mel, harm, bassn, step=0.09, last=0.35):
        a = seq([tone(note(n), step, "pulse", 0.45, duty=0.25) for n in mel[:-1]] + [tone(note(mel[-1]), last, "pulse", 0.45, vib=0.35, release=0.2)])
        b = seq([tone(note(n), step, "pulse", 0.3, duty=0.125) for n in harm[:-1]] + [tone(note(harm[-1]), last, "pulse", 0.3, release=0.2)])
        c = seq([tone(note(n), step * 2, "tri", 0.6, k=2) for n in bassn[:-1]] + [tone(note(bassn[-1]), last, "tri", 0.6, release=0.2, k=2)])
        return echo(mix(a, b, c), 0.11, 0.28, 2)

    write("win", fanfare([72, 76, 79, 84, 79, 84], [64, 67, 72, 76, 72, 76], [48, 55, 48, 43, 48], 0.08, 0.4), 0.55)
    write("evolve", mix(fanfare([67, 71, 74, 79, 83, 86], [59, 62, 67, 71, 74, 79], [43, 50, 55, 43, 55], 0.09, 0.5),
                        at(arp([91, 95, 98], 0.5, step=0.03, vol=0.18), 0.45)), 0.55)
    write("hatch", seq([tone(1800, 0.04, "noise", 0.5, decay=40, k=3), rest(0.08), tone(1800, 0.04, "noise", 0.5, decay=40, k=3), rest(0.1),
                        fanfare([72, 76, 79], [67, 72, 76], [48, 55], 0.07, 0.3)]), 0.5)
    write("sad", seq([tone(note(n), 0.17, "pulse", 0.45, release=0.08, duty=0.5, vib=0.3) for n in (67, 66, 65)] +
                     [tone(note(64), 0.5, "pulse", 0.45, release=0.35, duty=0.5, vib=0.6, slide=-0.03)], gap=0.03), 0.48)
    music_box = seq([tone(note(n), 0.16, "tri", 0.5, release=0.12, decay=6, k=3) for n in (79, 76, 72, 76, 79, 84, 83, 79, 84)], gap=0.0)
    write("music", echo(music_box, 0.16, 0.35, 3), 0.45)

    # --- Games -----------------------------------------------------------------------------
    write("jump", tone(note(62), 0.16, "pulse", 0.5, slide=1.0, duty=0.125, sweep=0.3, release=0.06), 0.42)
    write("land", mix(tone(note(43), 0.07, "tri", 0.7, slide=-0.5, k=2), tone(900, 0.05, "noise", 0.3, decay=40, k=6)), 0.4)
    write("bump", seq([mix(tone(note(40), 0.12, "pulse", 0.6, slide=-0.4, duty=0.5), tone(600, 0.1, "noise", 0.4, decay=25, k=6)),
                       tone(note(52), 0.25, "pulse", 0.4, slide=-0.35, duty=0.5, vib=0.8)]), 0.5)
    write("wall", tone(note(79), 0.03, "tri", 0.5, release=0.02, k=2), 0.3)
    write("paddle", mix(tone(note(67), 0.05, "pulse", 0.5, duty=0.5, release=0.03), tone(note(43), 0.05, "tri", 0.5, k=2)), 0.4)
    write("clink", mix(tone(note(96), 0.06, "square", 0.4, decay=40, k=2), tone(note(103), 0.04, "square", 0.25, decay=50, k=2)), 0.35)
    for i in range(8):
        n = PENTA[i]
        write(f"brick{i + 1}", mix(tone(note(n), 0.07, "pulse", 0.5, duty=0.25, release=0.05, decay=8),
                                   tone(2500, 0.03, "noise", 0.25, decay=60, k=3)), 0.4)
        chord = [PENTA[i] - 12, PENTA[i] - 8 if i % 2 == 0 else PENTA[i] - 9, PENTA[i] - 5]
        write(f"chain{i + 1}", echo(mix(arp(chord + [PENTA[i]], 0.12 + 0.02 * i, step=0.03, vol=0.5, duty=0.25),
                                        at(tone(note(PENTA[i]), 0.12, "pulse", 0.4, duty=0.125, vib=0.3), 0.06)), 0.08, 0.3, 2), 0.45)
    write("swap", seq([tone(note(69), 0.035, "tri", k=3), tone(note(74), 0.05, "tri", k=3)]), 0.35)
    write("home", echo(seq([tone(note(81), 0.04, "pulse", duty=0.125), tone(note(88), 0.1, "pulse", duty=0.125, vib=0.3)]), 0.07, 0.3, 2), 0.4)
    write("drop", tone(note(64), 0.08, "tri", 0.5, slide=-0.4, k=3), 0.28)
    write("flip", mix(tone(note(72), 0.05, "pulse", 0.4, duty=0.125, sweep=0.4, slide=0.2), tone(7000, 0.02, "noise", 0.15, k=2)), 0.35)
    write("pair", echo(seq([tone(note(84), 0.06, "pulse", duty=0.25), tone(note(91), 0.14, "pulse", duty=0.25, vib=0.3)]), 0.08, 0.3, 2), 0.45)
    write("point", tone(note(84), 0.06, "pulse", 0.4, duty=0.125, release=0.04), 0.3)
    write("levelup", echo(arp([72, 76, 79, 84, 88, 91], 0.36, step=0.045, vol=0.5, duty=0.25), 0.09, 0.3, 2), 0.45)
    write("life_lost", seq([tone(note(n), 0.08, "pulse", 0.5, duty=0.5) for n in (72, 67, 64)] +
                           [tone(note(60), 0.3, "pulse", 0.5, duty=0.5, vib=0.8, slide=-0.1)]), 0.48)
    write("life_up", echo(seq([tone(note(n), 0.05, "pulse", 0.45, duty=0.25) for n in (72, 76, 79, 84, 88)]), 0.08, 0.3, 2), 0.45)

    # --- Music loops for the arcade ----------------------------------------------------------
    # Upbeat (Catch, Bounce, Hop, Left or Right): C, Am, F, G.
    lead = melody("E5:0.5 G5:0.5 C6:1 B5:0.5 G5:0.5 "
                  "A5:1 E5:0.5 A5:0.5 C6:0.5 B5:0.5 A5:1 "
                  "F5:0.5 A5:0.5 C6:0.5 A5:0.5 D6:1 C6:0.5 A5:0.5 "
                  "B5:0.5 G5:0.5 D5:0.5 G5:0.5 B5:1 -:1")
    x, ln = song(140, 4, [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]], lead)
    write_loop("loop_arcade", x, ln, 0.55)
    # Mysterious (Maze): Am, F, Dm, E, slow, a bell-like triangle lead, no snare.
    lead = melody("A5:1.5 C6:0.5 B5:1 E5:1 "
                  "F5:1.5 A5:0.5 G5:2 "
                  "D5:1 F5:1 A5:1.5 G5:0.5 "
                  "G#5:2 E5:1 -:1")
    x, ln = song(96, 4, [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]], lead, bass_style="long", drums="soft",
                 lead_kind="tri", arp_vol=0.08, lead_vol=0.4)
    write_loop("loop_maze", x, ln, 0.5)
    # Calm (Match, Hue, Memory): F, G, Em, Am.
    lead = melody("A5:1 C6:1 F5:0.5 G5:0.5 A5:1 "
                  "B5:1 D6:1 G5:1 -:1 "
                  "G5:0.5 B5:0.5 E6:1 D6:0.5 B5:0.5 G5:1 "
                  "A5:1 E5:1 C6:1.5 -:0.5")
    x, ln = song(108, 4, [[53, 57, 60], [55, 59, 62], [52, 55, 59], [57, 60, 64]], lead, bass_style="long", drums="soft",
                 arp_vol=0.1, lead_vol=0.3)
    write_loop("loop_calm", x, ln, 0.5)
    print("wrote sounds to", OUT)


if __name__ == "__main__":
    main()
