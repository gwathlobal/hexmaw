#!/usr/bin/env python3
"""Cut a stretch out of a 16-bit stereo .wav, keep FROM..TO, and splice out each GAP (a fade to
silence the generator put mid-piece): the music before the fade is cut on a beat just before the
fade begins and joined to the beat of the first attack after the silence, each piece's beat found
from its own onsets, so the beat runs on. Prints where each cut fell. Then cut the loop from the
result with make_loop.py.

  tools/splice_gaps.py audio/music/boss-plan4-2.wav /tmp/b.wav --from 60 --to 105.6 --gap 88 95.5"""
import argparse, wave, numpy as np

def db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)

def main():
    p = argparse.ArgumentParser()
    p.add_argument("src"); p.add_argument("out")
    p.add_argument("--from", dest="t0", type=float, required=True)
    p.add_argument("--to", dest="t1", type=float, required=True)
    p.add_argument("--gap", nargs=2, type=float, action="append", default=[],
                   help="a window holding one fade and silence, seconds")
    p.add_argument("--xfade", type=float, default=0.012)
    a = p.parse_args()
    w = wave.open(a.src); sr = w.getframerate()
    s = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, 2).astype(float) / 32768
    mono = s.mean(1)
    f = int(sr * 0.005)                       # 5 ms frames
    lev = np.array([db(mono[i:i + f]) for i in range(0, len(mono) - f, f)])
    t = lambda i: i * f / sr
    onset = np.maximum(0, lev[4:] - lev[:-4])  # rise over 20 ms
    onset = np.concatenate([np.zeros(4), onset])
    keep = []; cur = a.t0
    for g0, g1 in sorted(a.gap):
        i0, i1 = int(g0 * sr / f), int(g1 * sr / f)
        q = i0 + int(np.argmin([db(mono[j * f:(j + 40) * f]) for j in range(i0, i1)]))   # quietest 0.2 s
        # where it resumes: the first frame after the quietest louder than -30 dB, then its attack
        r = next(j for j in range(q, i1 + 400) if lev[j] > -30)
        resume = r - 4 + int(np.argmax(onset[r - 4:r + 8]))
        # where the fade began: the last frame before Q whose 0.2 s level is within 3 dB of the 4 s before
        fade = q
        for j in range(q, i0 - 800, -1):
            ref = np.median(lev[j - 800:j])
            if np.mean(lev[j:j + 40]) >= ref - 3:
                fade = j; break
        # the beat: its period from the onsets of the 8 s before the fade, its phase there and after
        # the silence; the cut falls on a beat of the first and the join on a beat of the second
        fr = sr / f
        seg = onset[fade - int(8 * fr):fade] - onset[fade - int(8 * fr):fade].mean()
        ac = np.correlate(seg, seg, "full")[len(seg) - 1:]
        lags = range(int(0.3 * fr), int(0.75 * fr))
        P = max(lags, key=lambda l: ac[l])
        def phase(j0, j1):
            sc = [onset[j0 + k:j1:P].sum() for k in range(P)]
            return (j0 + int(np.argmax(sc))) % P
        p1 = phase(fade - int(8 * fr), fade)
        p2 = phase(resume, resume + int(6 * fr))
        cut = fade - int(0.15 * fr); cut -= (cut - p1) % P
        join = resume - ((resume - p2 + P // 2) % P - P // 2)
        keep.append((cur, t(cut) - 0.004)); cur = t(join) - 0.004
        print(f"gap {g0}-{g1}: beat {P * f / sr * 1000:.0f} ms; fade from {t(fade):.2f} s, cut on the beat at "
              f"{t(cut):.2f} s, joined to the beat at {t(join):.2f} s (the first attack at {t(resume):.2f}); "
              f"{t(join) - t(cut):.2f} s taken out")
    keep.append((cur, a.t1))
    x = int(a.xfade * sr); parts = []
    for k, (b0, b1) in enumerate(keep):
        seg = s[int(b0 * sr):int(b1 * sr)].copy()
        if parts:
            ramp = np.linspace(0, 1, x)[:, None]
            prev = parts[-1]
            tail = prev[-x:] * np.cos(ramp * np.pi / 2) + seg[:x] * np.sin(ramp * np.pi / 2)
            parts[-1] = np.concatenate([prev[:-x], tail]); seg = seg[x:]
        parts.append(seg)
    y = np.clip(np.concatenate(parts), -1, 32767 / 32768)
    o = wave.open(a.out, "wb"); o.setnchannels(2); o.setsampwidth(2); o.setframerate(sr)
    o.writeframes((y * 32768).astype(np.int16).tobytes()); o.close()
    print(f"{a.out}: {len(y) / sr:.2f} s")

main()
