#!/usr/bin/env python3
"""Make a whole generated piece, start to finish, a game loop: for a piece that has a beginning and
an end and dies away into silence, so the loop's only join is that silence running into its first
note (the boss's themes, music.lisp).

  tools/whole_loop.py audio/music/boss-plan8-1.wav data/music/boss-1.ogg --loudness -11

It starts at the piece's first sound (the first 5 ms over --threshold dBFS), keeps everything to the
file's end, the last chord's ringing out included, fades the last --tail seconds to nothing so the
restart doesn't click, and is levelled and encoded as make_loop.py does (--loudness, Ogg Vorbis,
checked to hold the same sample count). It says which seconds are silent (under -35 dBFS), so a
piece the generator broke off in the middle shows. --twice PATH writes the loop twice over, to
hear the restart.

Cutting loops out of generated music by matching two moments (make_loop.py), on bar lines, at the
generator's own fades, or between bookends of a steady bed or drums alone always left a join that
could be heard; a piece that ends is a join every listener knows.
"""

import argparse
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_loop as ml  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src", type=Path, help="generated piece, 16-bit stereo .wav")
    ap.add_argument("out", type=Path, help="the game's loop, .ogg")
    ap.add_argument("--threshold", type=float, default=-50.0, help="dBFS the first sound rises over")
    ap.add_argument("--tail", type=float, default=0.2, help="seconds faded to nothing at the end")
    ap.add_argument("--loudness", type=float, help="integrated loudness to bring the loop to, LUFS")
    ap.add_argument("--quality", type=float, default=0.5, help="Vorbis quality, -0.1 to 1")
    ap.add_argument("--twice", type=Path, help="write the loop twice over here")
    args = ap.parse_args()

    audio, rate = ml.read_wav(args.src)
    mono = audio.mean(1)
    f = rate // 200
    n = len(mono) // f
    lev = 10 * np.log10(np.mean(mono[:n * f].reshape(n, f) ** 2, 1) + 1e-12)
    start = int(np.argmax(lev > args.threshold)) * f
    seconds = [10 * np.log10(np.mean(mono[i * rate:(i + 1) * rate] ** 2) + 1e-12)
               for i in range(len(mono) // rate)]
    print(f"{args.src}: {len(mono) / rate:.1f} s, starts at {start / rate:.3f} s; silent seconds "
          f"{[i for i, d in enumerate(seconds) if d < -35] or 'none'}")
    loop = audio[start:].copy()
    t = int(args.tail * rate)
    loop[-t:] *= np.cos(np.linspace(0, np.pi / 2, t))[:, None]
    loop = ml.set_level(loop, rate, args.loudness)
    wav = args.src.with_name(f"{args.src.stem}-loop.wav")
    loop, frames = ml.encode_loop(loop, rate, wav, args.out, args.quality)
    if args.twice:
        ml.write_wav(args.twice, np.concatenate([loop, loop]), rate)
    print(f"loop {len(loop) / rate:.2f} s in {wav}")
    print(f"{args.out}: {args.out.stat().st_size / 1e6:.1f} MB, holds the same {frames} frames")


if __name__ == "__main__":
    main()
