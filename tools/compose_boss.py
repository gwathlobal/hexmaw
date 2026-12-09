#!/usr/bin/env python3
"""Compose the boss's theme as MIDI and render it through a General MIDI soundfont.

  tools/compose_boss.py sting audio/sfx/boss-sting-1.wav
  tools/compose_boss.py 1 audio/music/boss-1 /tmp/boss-1.ogg

Only the sting ships: the game's boss themes are generated now (*boss-themes*, music.lisp), this
one's halves having sounded pseudo-epic. They still render, to listen to.

One theme in three parts: the loop of the fight's first half (1), the loop of its second (2),
from the boss's turn at half health on, the same theme and chords scored fuller and driven twice
as hard, and the sting that strikes as the arena's gate drops (sting), a one-shot the game plays
as a first-person clip (tools/make_sfx.py makes it data/sfx/boss-sting.ogg; the game crossfades
from 1 to 2 at the turn, music.lisp).

The loops are 40 bars of 4/4 in F minor, a key no other track uses, at 0.48 s a beat (125 BPM),
76.8 s each: a funeral weight that the second half breaks into a charge. The chords keep to F
minor's darkest: F minor, the Neapolitan G flat, D flat, B flat minor, and the major dominant C
whose E natural leans on the tonic. Five 8-bar sections: the theme low on horns over a church
organ's pedal, a string ostinato and a tolling bell; the theme on trombones and tuba under a
choir; a contrast in D flat and G flat, the choir's counter-melody; the theme again, strings an
octave over the horns; and a build of brass stabs and timpani back into the first bar. The second
half has the same five, with violins in sixteenths, the organ's full chords, the theme on trumpets
over the horns, a bass drum on every beat and a snare on the backbeat.

tools/midi_music.py renders the loops: twice in a row, the second pass kept, which joins without
a crossfade, brought to --loudness (-11 LUFS, the combat loops' level) and encoded to OUT. The
sting is rendered once, its tail kept until it is silent, and written as a wav for make_sfx.py.
"""

import random
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from midi_music import RATE, SOUNDFONT, chord_tones, pitch, render, run, write_midi  # noqa: E402

BEAT_US = 480000  # 0.48 s a beat, 125 BPM
BARS = 40

# --- The piece ---------------------------------------------------------------------------

CHORDS = ("Fm Fm Db C  Fm Gb Fm C "    # A: the theme low on horns, organ pedal, bell
          "Bbm Fm Db Eb Fm Gb C C "    # B: trombones and tuba, the choir holding the chords
          "Db Db Bbm Bbm Gb Gb C C "   # C: the choir's counter-melody
          "Fm Fm Db C  Fm Gb Fm C "    # D: the theme, strings over the horns
          "Fm Db Gb C  Fm Db C C").split()  # E: stabs and timpani, back into the first bar

THEME = [
    [("F3", 1, 1.5), ("Ab3", 2.5, .5), ("C4", 3, 1), ("Db4", 4, 1)],
    [("C4", 1, 2), ("Ab3", 3, 1), ("F3", 4, 1)],
    [("Db4", 1, 1.5), ("F4", 2.5, .5), ("Ab4", 3, 1), ("Gb4", 4, 1)],
    [("E4", 1, 2), ("G4", 3, 1), ("E4", 4, 1)],
    [("F4", 1, 1.5), ("G4", 2.5, .5), ("Ab4", 3, 1), ("C5", 4, 1)],
    [("Bb4", 1, 1), ("Ab4", 2, 1), ("Gb4", 3, 1), ("F4", 4, 1)],
    [("Ab4", 1, 1.5), ("G4", 2.5, .5), ("F4", 3, 1), ("C4", 4, 1)],
    [("E4", 1, 2), ("C4", 3, 1), ("G3", 4, 1)],
]
# B's tune: the theme's second phrase answered low.
ANSWER = [
    [("Bb2", 1, 1.5), ("Db3", 2.5, .5), ("F3", 3, 1), ("Gb3", 4, 1)],
    [("F3", 1, 2), ("C3", 3, 1), ("Ab2", 4, 1)],
    [("Db3", 1, 1.5), ("F3", 2.5, .5), ("Ab3", 3, 1), ("F3", 4, 1)],
    [("Eb3", 1, 2), ("G3", 3, 1), ("Bb3", 4, 1)],
    [("Ab3", 1, 1.5), ("G3", 2.5, .5), ("F3", 3, 1), ("C3", 4, 1)],
    [("Db3", 1, 1), ("Bb2", 2, 1), ("Gb2", 3, 2)],
    [("C3", 1, 2), ("E3", 3, 1), ("G3", 4, 1)],
    [("C3", 1, 2), ("Bb2", 3, 1), ("G2", 4, 1)],
]
COUNTER = [
    [("Ab4", 1, 4)],
    [("F4", 1, 2), ("Ab4", 3, 2)],
    [("Bb4", 1, 3), ("Ab4", 4, 1)],
    [("F4", 1, 4)],
    [("Gb4", 1, 2), ("Bb4", 3, 2)],
    [("Db5", 1, 3), ("Bb4", 4, 1)],
    [("C5", 1, 2), ("Bb4", 3, 1), ("G4", 4, 1)],
    [("E4", 1, 4)],
]

PARTS = {
    "violins":   dict(channel=0, program=48, volume=84, pan=40, reverb=50),
    "cellos":    dict(channel=1, program=42, volume=96, pan=76, reverb=45),
    "basses":    dict(channel=2, program=43, volume=100, pan=64, reverb=40),
    "strings":   dict(channel=3, program=48, volume=88, pan=60, reverb=55),
    "horns":     dict(channel=4, program=60, volume=112, pan=58, reverb=60),
    "trombones": dict(channel=5, program=57, volume=100, pan=70, reverb=50),
    "tuba":      dict(channel=6, program=58, volume=100, pan=64, reverb=45),
    "choir":     dict(channel=7, program=52, volume=88, pan=64, reverb=75),
    "organ":     dict(channel=8, program=19, volume=70, pan=64, reverb=70),
    "drums":     dict(channel=9, program=0, volume=100, pan=64, reverb=45),
    "timpani":   dict(channel=10, program=47, volume=104, pan=64, reverb=55),
    "taiko":     dict(channel=11, program=116, volume=106, pan=64, reverb=50),
    "bell":      dict(channel=12, program=14, volume=80, pan=50, reverb=80),
    "trumpets":  dict(channel=13, program=56, volume=96, pan=52, reverb=55),
    "hits":      dict(channel=14, program=55, volume=76, pan=64, reverb=60),
}
BASS_DRUM, SNARE, LOW_TOM, MID_TOM, HIGH_TOM, CRASH = 36, 38, 45, 47, 50, 49


def low(chord):
    """The chord's root between E2 and Eb3, the cellos' octave, and its triad."""
    root, triad = chord_tones(chord)
    return 40 + (root - 40) % 12, triad


def compose_half(rng, second):
    """Every note of a loop, the first half's or, SECOND, the second's."""
    notes = []

    def add(part, bar, beat, length, note, velocity):
        v = max(1, min(127, velocity + rng.randint(-5, 5)))
        notes.append((part, bar * 4 + beat - 1, length, note, v))

    def melody(part, bar, phrase, velocity, shift=0):
        for name, beat, length in phrase:
            add(part, bar, beat, length * 0.92, pitch(name) + shift, velocity + (8 if beat == 1 else 0))

    for bar, chord in enumerate(CHORDS):
        section, i8 = bar // 8, bar % 8
        root, triad = low(chord)
        timpani = root - 12 if root > 47 else root

        # The organ: a pedal of root and fifth in the first half, the whole chord in the second.
        add("organ", bar, 1, 3.95, root - 12, 70)
        add("organ", bar, 1, 3.95, root - 5, 64)
        if second:
            for t in triad:
                add("organ", bar, 1, 3.95, root + 12 + t, 62)

        # Low strings: an ostinato in eighths on the root, its fifth and octave; violins in
        # sixteenths up the chord in the second half.
        for i, step in enumerate((0, 0, 7, 0, 0, 7, 12, 7)):
            add("cellos", bar, 1 + i * 0.5, 0.42, root + step, 96 if i % 2 == 0 else 74)
            if i % 2 == 0 or second:
                add("basses", bar, 1 + i * 0.5, 0.42, root - 12, 92 if i % 2 == 0 else 70)
        if second:
            arp = [12 + triad[0], 12 + triad[1], 12 + triad[2], 24]
            for i in range(16):
                add("violins", bar, 1 + i * 0.25, 0.2, root + 12 + arp[i % 4], 80 if i % 4 == 0 else 60)

        # The tunes.
        if section in (0, 3):
            if second:
                melody("trumpets", bar, THEME[i8], 100, shift=12)
                melody("horns", bar, THEME[i8], 108)
            else:
                melody("horns", bar, THEME[i8], 104, shift=-12 if section == 0 else 0)
            if section == 3:
                melody("strings", bar, THEME[i8], 84, shift=12)
        elif section == 1:
            melody("trombones", bar, ANSWER[i8], 108)
            melody("tuba", bar, ANSWER[i8], 86, shift=-12)
            for t in triad:
                add("choir", bar, 1, 3.9, root + 12 + t, 78 if second else 66)
            if second:
                melody("horns", bar, ANSWER[i8], 92, shift=12)
        elif section == 2:
            melody("choir", bar, COUNTER[i8], 92 if second else 84)
            if second:
                melody("strings", bar, COUNTER[i8], 80)
            melody("horns", bar, [(n, b, l) for n, b, l in COUNTER[i8]], 70, shift=-12)
        else:
            # E: brass stabs on 1, the and of 2 and 4, a timpani roll in its last two bars.
            for beat, length in ((1, 0.6), (2.5, 0.4), (4, 0.6)):
                add("trombones", bar, beat, length, root, 100)
                add("trombones", bar, beat, length, root + 7, 92)
                add("tuba", bar, beat, length, root - 12, 100)
                if second:
                    for t in triad:
                        add("trumpets", bar, beat, length * 0.8, root + 12 + t, 90)
            if second:
                melody("horns", bar, THEME[i8 % 4 + 4], 100)

        # The bell tolls every fourth bar, on the root, in the first half's opening sections.
        if bar % 4 == 0 and (not second or section in (0, 3)):
            add("bell", bar, 1, 3.5, pitch("F4") if chord == "Fm" else root + 24, 92)
        # An orchestra hit at each section's start.
        if i8 == 0:
            add("hits", bar, 1, 0.5, root + 12, 96)

        # Drums. First half: taiko and timpani on 1 and 3, a bass drum on 1, a slow funeral weight.
        # Second: a bass drum every beat, a snare on 2 and 4, taiko eighths, a crash every two bars.
        for beat in (1, 3):
            add("taiko", bar, beat, 0.5, 48, 112)
            add("timpani", bar, beat, 0.9, timpani, 100)
        if second:
            for beat in (1, 2, 3, 4):
                add("drums", bar, beat, 0.25, BASS_DRUM, 112 if beat in (1, 3) else 98)
            for beat in (2, 4):
                add("drums", bar, beat, 0.25, SNARE, 92)
            for beat in (1.5, 2, 2.5, 3.5, 4, 4.5):
                add("taiko", bar, beat, 0.3, 48, 82)
            if bar % 2 == 0:
                add("drums", bar, 1, 2, CRASH, 92)
        else:
            add("drums", bar, 1, 0.5, BASS_DRUM, 110)
            add("taiko", bar, 4.5, 0.4, 48, 84)
            if bar % 8 == 0:
                add("drums", bar, 1, 2, CRASH, 88)
        if i8 == 7:
            # A tom fill into the next section, and a timpani roll.
            for i, tom in enumerate((HIGH_TOM, HIGH_TOM, MID_TOM, MID_TOM, LOW_TOM, LOW_TOM, LOW_TOM, LOW_TOM)):
                add("drums", bar, 3 + i * 0.25, 0.2, tom, 74 + 4 * i)
            for i in range(8):
                add("timpani", bar, 3 + i * 0.25, 0.25, timpani, 64 + 5 * i)
        if section == 4 and i8 >= 6:
            for i in range(16):
                add("timpani", bar, 1 + i * 0.25, 0.25, timpani, 60 + 2 * i + (i8 - 6) * 16)
    return notes


def compose_sting(rng):
    """The sting: a hit and the whole orchestra on F minor's chord with G flat grinding in, a
    timpani roll swelling under it, then a last low stab: one 4/4 bar and its ring."""
    notes = []

    def add(part, beat, length, note, velocity):
        notes.append((part, beat, length, note, max(1, min(127, velocity + rng.randint(-3, 3)))))

    f2, f3 = pitch("F2"), pitch("F3")
    add("hits", 0, 0.6, f3, 118)
    add("hits", 0, 0.6, f3 + 12, 110)
    add("drums", 0, 2, CRASH, 110)
    add("drums", 0, 0.5, BASS_DRUM, 124)
    add("taiko", 0, 0.5, 48, 124)
    add("timpani", 0, 1, f2, 120)
    for part, notes_, velocity in (("trombones", ("F3", "Ab3", "C4", "Gb4"), 110),
                                   ("horns", ("F4", "Ab4", "C5"), 112),
                                   ("tuba", ("F2",), 112),
                                   ("trumpets", ("C5", "F5"), 100),
                                   ("choir", ("F4", "Ab4", "C5", "F5"), 100),
                                   ("organ", ("F2", "C3", "F3", "Ab3", "C4"), 80),
                                   ("basses", ("F2",), 110),
                                   ("cellos", ("F3",), 104),
                                   ("strings", ("F4", "Ab4", "C5", "Gb5"), 90)):
        for name in notes_:
            add(part, 0, 3.2, pitch(name), velocity)
    for i in range(12):
        add("timpani", 0.5 + i * 0.25, 0.25, f2, 60 + 5 * i)
    add("hits", 3.5, 0.5, f3, 124)
    add("drums", 3.5, 0.5, BASS_DRUM, 127)
    add("taiko", 3.5, 0.5, 48, 127)
    add("timpani", 3.5, 1.5, f2, 124)
    add("tuba", 3.5, 2.5, f2 - 12, 118)
    add("basses", 3.5, 2.5, f2, 118)
    add("trombones", 3.5, 2.5, f3, 116)
    add("drums", 3.5, 3, CRASH, 116)
    return notes


def write_sting(out):
    """Render the sting once and write it, its tail kept until it falls silent, to OUT."""
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    midi = out.with_suffix(".mid")
    write_midi(midi, compose_sting(random.Random(1)), PARTS, 1, BEAT_US, passes=1, tail_beats=10)
    audio = render(midi, out.with_name(out.stem + "-render.wav"), SOUNDFONT, 0.4)
    loud = np.nonzero(np.abs(audio).max(1) > 10 ** (-60 / 20))[0]
    audio = audio[:loud[-1] + int(0.05 * RATE)]
    fade = min(len(audio), int(0.3 * RATE))
    audio[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    audio *= 0.95 / np.abs(audio).max()
    with wave.open(str(out), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((audio * 32767).astype(np.int16).tobytes())
    print(f"{out}: {len(audio) / RATE:.2f} s")


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("1", "2", "sting"):
        sys.exit(__doc__)
    which = sys.argv.pop(1)
    if which == "sting":
        if len(sys.argv) != 2:
            sys.exit(__doc__)
        write_sting(sys.argv[1])
    else:
        run(__doc__, lambda rng: compose_half(rng, which == "2"), PARTS, BARS, BEAT_US,
            loudness=-11.0, gain=0.4)
