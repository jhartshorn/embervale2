"""Render the original Embervale score. Requires numpy, scipy and soundfile.

Pass one or more cue names to render just those parts. No synthesizer, samples
or Python installation is needed to play the game.
"""
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.fft import rfft, irfft

RATE = 32000
TAU = 2 * np.pi
OUTPUT = Path(__file__).resolve().parents[1] / "assets/audio/music"

# Scale intervals from D. The open D/A fifth connects the modes at transitions.
SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "hijaz": [0, 1, 4, 5, 7, 8, 10],
}

# Eight bars of melody, harmony in the statement and bridge, picking pattern
# (indices into an open chord), then the two solo voices and accompaniment.
# One character per eighth note. 1 is D4, 8 is D5, 0 is C, v is low A.
# Dots rest, dashes extend. Dynamics and instrumentation vary on the return.
PARTS = {
    "title": (82, "dorian", "17451645", "34671451", "0.213.24", "flute horn harp",
              "1--25-43 2---..v0 1-4-6--5 5---..32 1--235-8 7--65-31 4--32-10 1-----.."),
    "hearth": (92, "major", "14516351", "26435145", "02.1.3", "pipe harp lute",
               "3--212 4--6-4 5-2-0- 1---.v 3-56-5 8--7-5 2--320 1----."),
    "ridge": (84, "minor", "16715471", "34651761", "0..1.20.", "horn flute dulcimer",
              "5---1-2- 3----.32 0---2--- 1-----.. v--05--- 4--3.1-4 2---0--- 1-------"),
    "basin": (72, "dorian", "13714521", "41263751", "0.2.41..", "glass reed harp",
              "1----.2- 3--5-3.. 2---0-2- 1-----.. 4--6--54 3---.2-1 2--4-2.. 1-------"),
    "coast": (104, "mixolydian", "17144571", "46371451", "021.23", "flute pipe lute",
              "5--321 0-2-4- 3--5-8 6----. 4--456 5-2--3 4-20-2 1---.3"),
    "forest": (86, "dorian", "14173741", "23461741", "0.312.4.", "pipe glass harp",
               "1-35--.3 4..16-54 3---2-1- 0---..v0 3--578-5 4--20-2- 1-46--54 3-2-1-.."),
    "hills": (98, "mixolydian", "11457141", "43764571", "0.2412", "lute reed harp",
              "13-5-3 2-1-.3 4-6-54 2----. 4-24-0 3--5-3 4--321 1---.v"),
    "plains": (94, "lydian", "12516321", "26521751", "01.23.42", "flute horn lute",
               "1--35--- 6--42--4 5-7--9-7 8----.75 6---3--2 3---5--- 4--62--3 1----..."),
    "mire": (68, "phrygian", "12416321", "41632421", "0..21...", "reed glass marimba",
             "v--1-2-1 2---..0- 1-4---3- 1------- 6---3--- 5--3..12 4--2-0-- 1----..."),
    "desert": (96, "hijaz", "12141321", "42161341", "012.312.", "reed lute dulcimer",
               "1-231--v 0--2.42- 3--55-32 4----.65 3-5-87-6 5---3-12 42-0.21- 1-----.."),
    "lake": (70, "major", "16342511", "45362451", "0.2..4", "harp flute glass",
             "8--5.. 6--3.. 5--73- 4----. 2-4--6 5--2-0 1---3- 1-----"),
    "upland": (78, "dorian", "14713451", "67541471", "01..32..", "horn pipe harp",
               "1--5--8- 6---..4- 7--54--2 3---1--- 5----.78 6--4..1- 2--5-2-- 1-----.."),
    "camp": (74, "major", "16413541", "43265141", "012.31", "harp lute harp",
             "5--3-1 3--.12 4-32-1 3----. 5-7--5 2--.v0 1-4-32 1-----"),
    "fane": (64, "minor", "16173451", "41467151", "0...2...", "glass horn marimba",
             "1---5--- 6-----.. 5--31--- 0-----.. 3---.5-3 4---1--- 2------. v-------"),
    "sea_gate": (86, "dorian", "71744511", "64571721", "0..132", "reed horn lute",
                 "4---02 3---.. 2--4-- 1----. 4-6--5 2---0- 1--3-2 1-----"),
    "pressure_gallery": (88, "phrygian", "12614121", "43216421", "01.03.1.", "marimba reed dulcimer",
                         "1-.v1--. 2-.02--. 3-..1-.. v------. 4--12--4 3..15--- 2--0..v0 1-------"),
    "headworks": (82, "minor", "14516751", "34361751", "0.11.02.", "horn dulcimer marimba",
                  "5--.3--. 4-1-4--3 2---v--- 1-----.. 6--.1--. 7-2-4--2 5---.2-0 1-------"),
    "hush": (62, "phrygian", "12161521", "42612141", "0.....3.", "glass flute harp",
             "8------. 9---7--- 5------. 3------- 1--.5--- 2------- 4---2--. 1-------"),
    "headworks_hush": (66, "minor", "16413571", "34165471", "0..3.1..", "flute glass dulcimer",
                       "5---8--- 6----.53 4---1--- 3------- 5----.32 2---v--- 0---.2-0 1-------"),
    "victory": (84, "major", "14516341", "46251451", "021324.2", "horn flute harp",
                "1--35-8- 6---4-6- 5---2-0- 1----.12 3-568--6 7---5--- 4--321-2 1-----.."),
    "defeat": (66, "minor", "16714451", "34517651", "0..12.", "harp horn lute",
               "5--321 3----. 2--0-- 1----. 4---31 4--.32 2--v-- 1-----"),
    "pursuit": (136, "minor", "11671451", "46113721", "01021031", "horn reed cello",
                "v.1--v.1 3--21-.v 6-31-.3- 4-2-0-2- 1-.5--32 4-1-4-3- 2--v02-v 1---..v0"),
    "hunt": (142, "phrygian", "12164121", "64311241", "00102013", "reed horn cello",
             "1-1.2-1- 4-2--0.. 1-1.5-3- 6-3--1.. 4.4-1-4- 3.3-1-3- 2-02-4-2 1--v..v0"),
    "siege": (126, "phrygian", "11426121", "43162621", "01.02101", "horn marimba cello",
              "5-.51-1. 3-.32-1. 4-1-4--3 2---.20- 6-.63-3. 5--.3--1 4--2-0-v 1---..1."),
    "boss": (148, "minor", "16517451", "43657251", "00120132", "horn glass cello",
             "1--15-58 6--63-31 2--25-32 1--.v.0. 7--74-42 6--64-41 5-23-20- 1---.v01"),
    "lobby": (112, "mixolydian", "11457151", "34267151", "0.213.", "marimba pipe lute",
              "135.3. 5--.1. 4-61.4 2--.v. 0-24.2 3.5.8. 2-320. 1---.."),
    "commons": (126, "major", "14516351", "42651451", "0.213121", "pipe marimba lute",
                "3.13-5.3 4.16-4.1 2-57.520 1---.v12 3.56-8.6 7.35-3.7 5-23.2-0 1---..12"),
    "orchard": (142, "mixolydian", "17144571", "64371451", "012132", "reed lute marimba",
                "5.5358 7-24.2 3.5313 4--.16 4.6164 5-25.3 4.20.2 1---13"),
    "fen": (114, "dorian", "14712541", "46137451", "0.210.32", "marimba reed lute",
            "1..35.31 4..16.54 2.04-2-0 3-.1.v01 2..46.42 5..72.05 4.64-3-2 1-.v.01."),
    "cemetery": (138, "minor", "16174351", "46513751", "012.0132", "glass reed marimba",
                 "1.5.3-21 6.3.1-3- 5.8.5-32 4-20-.v0 1.4.6-54 3.5.7-53 2.5.2-0v 1---..v0"),
    "champion": (144, "dorian", "11471451", "34651741", "01031201", "reed horn cello",
                 "1.135--3 1.135--8 6.4-1.64 2--.0.2. 1.135--3 4.146--4 5.2-0.52 1---.v10"),
    "crown": (150, "hijaz", "11214121", "64312141", "01021203", "horn reed cello",
              "5--.3.15 8--.5.31 4.20-20. 1--.v.1. 4--.1.46 5--.3.15 2.42-0v. 1---.v01"),
}

# Relative strength of partials, attack, release, and free decay rate.
VOICES = {
    "lute": ([1, .55, .31, .11, .08, .12, .05, .03], .004, .27, 2.5),
    "harp": ([1, .42, .14, .03, .065, .02], .007, .68, 1.34),
    "dulcimer": ([1, .31, .4, .21, .1, .05, .025, .015], .003, .53, 1.9),
    "marimba": ([1, .17, .12, .34, .008, .07], .004, .18, 4.8),
    "glass": ([1, .38, .035, .04, .09], .011, 1.45, .97),
    "horn": ([1, .78, .42, .29, .12, .075, .04], .15, .3, 0),
    "reed": ([1, .18, .46, .07, .20, .04, .045], .06, .135, 0),
    "flute": ([1, .30, .075, .03, .01], .075, .18, 0),
    "pipe": ([1, .24, .18, .09, .01, .02], .042, .11, 0),
    "strings": ([1, .61, .38, .24, .2, .12, .09, .07, .05, .03], .48, .76, 0),
    "cello": ([1, .65, .5, .31, .24, .22, .12, .10, .11, .07, .04], .025, .084, 3.3),
}


@lru_cache(maxsize=240)
def note(voice, midi, length, variation):
    harmonics, attack, release, decay = VOICES[voice]
    rng = np.random.default_rng(midi * 7 + variation)
    t = np.arange(round((length + release) * RATE), dtype=np.float32) / RATE
    hz = 440 * 2 ** ((midi - 69) / 12)
    envelope = np.sin(np.minimum(1, t / min(attack, length * .5)) * np.pi / 2) ** 2
    envelope *= np.cos(np.maximum(0, (t - length) / release) * np.pi / 2) ** 2
    wave = np.zeros_like(t)
    # The section bows independently. Solo winds settle into vibrato after
    # the scoop, with a little band-limited breath at the mouth of the pipe.
    players = 5 if voice == "strings" else (2 if voice == "dulcimer" else 1)
    for _ in range(players):
        f = hz * rng.uniform(.995, 1.005) if players > 1 else hz
        phase = TAU * f * t
        if not decay:
            vibrato = TAU * rng.uniform(4.4, 5.8) * t + rng.uniform(0, TAU)
            phase += f * (.00062 * np.minimum(1, t * 3) * np.sin(vibrato) + .0035 * np.exp(-32 * t))
            phase += f * .001 * np.sin(7 * t + rng.uniform(0, TAU))
        for h, level in enumerate(harmonics, 1):
            partial = h * (1 + .00034 * (h * h - 1)) if decay else h
            if voice == "glass":
                partial = [1, 2.003, 2.76, 4.07, 5.42][h - 1]
            if partial * f >= RATE * .43:
                break
            tone = np.sin(phase * partial + rng.uniform(0, TAU))
            if decay:
                tone *= np.exp(-decay * (1 + .43 * (h - 1)) * t)
            wave += tone * level * np.exp(-hz * h / 6100)
    wave /= np.sqrt(players * np.sum(np.square(harmonics)))
    if voice in ("pipe", "flute", "reed"):
        breath = signal.sosfilt(signal.butter(2, [950, 4600], "bandpass", fs=RATE, output="sos"),
                                rng.standard_normal(len(t)))
        wave += breath * (.033 + .13 * np.exp(-21 * t))
        envelope *= .85 + .15 * np.sin(t * 3.8)
    return wave * envelope


@lru_cache(maxsize=12)
def percussion(kind, variation):
    rng = np.random.default_rng(variation)
    t = np.arange(RATE, dtype=np.float32) / RATE
    noise = rng.standard_normal(len(t))
    if kind == "brush":
        wave = np.diff(noise, prepend=0) * np.exp(-29 * t) * .25
    else:
        f = {"low": 62, "frame": 132, "rim": 253}[kind] + variation * 2
        phase = TAU * f * (t - .012 * np.exp(-65 * t))
        skin = signal.sosfilt(signal.butter(2, 2400, fs=RATE, output="sos"), noise)
        wave = (np.sin(phase) + .44 * np.sin(1.54 * phase) + .18 * np.sin(2.19 * phase))
        wave = wave * np.exp(-(8 + f * .047) * t) + skin * np.exp(-44 * t) * .85
    return wave * np.minimum(1, t * 350)


def hall(mix, rng, depth):
    # Circular stereo convolution wraps the decay and early reflections into
    # the opening. Quantise length to a multiple of 1024 for a fast real FFT.
    t = np.arange(RATE * 3) / RATE
    for channel in range(2):
        ir = rng.normal(size=len(t)) * np.exp(-t * 3.7) * np.minimum(1, t * 24)
        ir = signal.sosfilt(signal.butter(2, [170, 5200], "bandpass", fs=RATE, output="sos"), ir)
        ir /= np.linalg.norm(ir)
        for delay in [.031, .046, .072, .113, .169]:
            ir[round(RATE * delay * rng.uniform(.88, 1.12))] += .37
        dry = mix[:, channel].copy()
        mix[:, channel] += depth * irfft(rfft(dry) * rfft(ir, len(dry)))
    return mix


DUNGEONS = {"fane", "sea_gate", "pressure_gallery", "headworks", "hush", "headworks_hush"}
ACTION = {"pursuit", "hunt", "siege", "boss", "champion", "crown"}
DANCE = {"lobby", "commons", "orchard", "fen", "cemetery"}
DEGREES = dict(zip("vwx0123456789", range(-3, 10)))


def render(name):
    tempo, mode, changes, bridge, picking, voices, melody = PARTS[name]
    lead, answer, plucked = voices.split()
    scale = SCALES[mode]
    rng = np.random.default_rng(sum(ord(c) for c in name))
    width = len(picking)
    bars = 32
    length = 1024 * round(RATE * bars * width * 30 / tempo / 1024)
    tick = length / (bars * width)
    mix = np.zeros((length, 2), dtype=np.float32)
    force = name in ACTION
    dance = name in DANCE
    quiet = name in DUNGEONS
    air = name in {"lake", "camp", "basin", "mire", "defeat"} or quiet

    def place(sound, start, gain, pan=0):
        at = round(start * tick + rng.normal() * RATE * .007) % length
        stereo = sound[:, None] * (gain * np.sqrt([1 - pan, 1 + pan]))
        end = min(length - at, len(sound))
        mix[at:at + end] += stereo[:end]
        if end < len(sound):
            mix[:len(sound) - end] += stereo[end:]

    def play(voice, degree, start, duration, gain, pan=0):
        key = 62 + 12 * ((degree - 1) // 7) + scale[(degree - 1) % 7]
        size = round(duration * tick / RATE, 3)
        place(note(voice, key, size, rng.integers(3)), start, gain * rng.uniform(.86, 1.13), pan)

    for bar, chord in enumerate(changes * 2 + bridge + changes):
        start = bar * width
        root = int(chord)
        section, i = divmod(bar, 8)
        bass = root - (14 if root < 5 else 21)
        weight = [1, .83, 1.05, .92][section]
        # Leave a breath in the middle of the walk. Low strings and a single
        # answering woodwind come forward as the picking recedes.
        if not dance or section != 1:
            play("strings", bass, start, width * .96, .24 * weight, -.08)
            for j, step in enumerate([4, 7, 9]):
                pitch = bass + step
                if pitch < -5:
                    pitch += 7
                if j == 2 and (force or i % 3 == 0):
                    continue
                play("strings", pitch, start + .12 * j, width * .93, .11 * weight, (-.5, .42, -.23)[j])
        if dance or force:
            for beat in range(0, width, 2):
                pitch = bass + (4 if beat == 4 else 0)
                play("cello" if force else "lute", pitch, start + beat, 1.35, .57)
        else:
            play("harp", bass + (7 if bass < -14 else 0), start, width, .28, .08)

        tones = [bass + x for x in (7, 11, 14, 16, 18)]
        if not air or section != 1 or i % 2:
            for j, slot in enumerate(picking):
                if slot == "." or (not force and section == 1 and j % 2):
                    continue
                pitch = tones[int(slot)]
                if section == 2 and i % 2 and not force:
                    pitch += 7
                if force:
                    pitch -= 7
                level = (.41 if force else .235) * (1 if j % 2 == 0 else .72)
                play(plucked, pitch, start + j, .78 if force else 2.6, level, -.31)
        if force or dance or name in {"desert", "coast", "hills", "plains", "upland", "title", "headworks"}:
            strength = .81 if force else (.50 if dance else .26)
            if section != 1 or force or dance:
                for j in range(width):
                    if j == 0 or (j == width - 3 and (force or dance)):
                        place(percussion("low", i % 3), start + j, strength)
                    if j == width // 2 or (i % 4 == 3 and j == width - 1):
                        place(percussion("frame", i % 3), start + j, strength * .7, .16)
                    if j % 2:
                        place(percussion("brush", j % 3), start + j, strength * .51, .37)
                    if force and j in (1, 6) and i % 2 == 1:
                        place(percussion("rim", i % 3), start + j + .5, .23, -.28)
        if section == 2:
            # A four-bar rising arch in the contrasting key area, followed by
            # a descending sequence. Keep the high line free for the reprise.
            for j, step in enumerate(([4, 7], [7, 9], [9, 11], [11, 9])[i if i < 4 else 7 - i]):
                play(answer, root + step - 7, start + j * width / 2, width * .47, .28, .27)
            if i % 2:
                play(lead, root, start, width * .88, .24, -.12)
            continue
        if section == 1 and i in (1, 3, 4, 6) and not (dance or force):
            continue
        phrase = melody.split()[i]
        assert len(phrase) == width
        for j, symbol in enumerate(phrase):
            if symbol in ".-":
                continue
            count = 1
            while j + count < width and phrase[j + count] == "-":
                count += 1
            pitch = DEGREES[symbol]
            voice = answer if section == 1 or (section == 3 and i < 4) else lead
            if voice in ("horn", "reed") or force:
                pitch -= 7
            play(voice, pitch, start + j, count * .91, .44 if not quiet else .32, .14)
            if section == 3 and count >= 2 and not quiet:
                play("harp" if not force else "strings", pitch - 7, start + j, count, .19, -.14)
    hall(mix, rng, .36 if air else (.16 if force or dance else .27))
    # Keep the same average level with peak headroom for simultaneous cues.
    target = .047 if quiet else (.069 if force else .058)
    mix *= target / np.sqrt(np.mean(mix ** 2))
    mix = .72 * np.tanh(mix / .72)
    sf.write(OUTPUT / (name + ".ogg"), mix, RATE, subtype="VORBIS", compression_level=.65)
    print(f"{name:20s} {length / RATE:5.1f}s   peak {np.max(abs(mix)):.3f}", flush=True)
    note.cache_clear()


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for cue in sys.argv[1:] or PARTS:
        render(cue)
