"""Forgewise v4 drop sounds: one per audio approach games use for big loot.
All original, synthesized from scratch (no samples, no borrowed melodies).

  drop_beam      ARPG loot beam: heavy metallic clank as the item hits the ground, then a pure
                 resonant tone that rings like a pillar of light (Diablo / PoE style)
  drop_reveal    Card-pack reveal: a magical suck-in whoosh, a beat of silence, then an orchestral
                 brass + choir hit with a glittering tail (card game style)
  drop_star      Gacha star: a meteor streak falling across the stereo field, then ascending star
                 chimes that bloom into a golden chord (gacha style)
  drop_chip      Chiptune treasure: square-wave arpeggio up to a held major chord (retro console style)
  drop_coins     Jackpot coins: slot-machine bell, then a shower of coins with a "ding" on top
  drop_synth     Synth drop: a sub-bass "whomp" with a filter sweep and a bright pluck (looter-shooter style)
"""
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, sawtooth, square

from make_sounds2 import (SR, T, bell, BELL, GLASS, GONG, band_noise, sub_thump, crack, riser,
                          stereo_reverb, finish, mixdown, env)
from make_sounds3 import saw_voice, choir, cymbal, timpani, whistle, rumble

rng = np.random.default_rng(41)


def metal_clank(sec=0.6, amp=0.8):
    """Inharmonic struck-metal body (a heavy item hitting stone)."""
    M = [(1.0, 1.0, 1.0), (2.13, 0.8, 1.4), (3.37, 0.6, 1.9), (4.62, 0.45, 2.6), (6.01, 0.3, 3.2)]
    y = bell(420.0, sec, 9.0, M) * 0.7 + bell(611.0, sec, 11.0, M) * 0.5
    return y * amp


def pure_tone(f, sec, attack=0.01, decay=0.6, vib=0.0):
    t = T(sec)
    ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * 4.8 * t))) / SR
    y = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    return y * np.minimum(1, t / attack) * np.exp(-t * decay) * np.clip((sec - t) / 0.3, 0, 1)


def reverse_swell(sec, lo=400, hi=6000, amp=0.3):
    t = T(sec)
    n = sosfilt(butter(2, [lo, hi], "bandpass", fs=SR, output="sos"), rng.normal(0, 1, len(t)))
    return n * (t / sec) ** 3 * amp


def sq(f, sec, duty=0.5, decay=3.0, amp=0.3):
    t = T(sec)
    y = square(2 * np.pi * f * t, duty)
    y = sosfilt(butter(2, 7000, "lowpass", fs=SR, output="sos"), y)
    return y * np.minimum(1, t / 0.003) * np.exp(-t * decay) * np.clip((sec - t) / 0.03, 0, 1) * amp


# ------------------------------------------------------------------ sounds
def drop_beam():
    parts = [(metal_clank(0.7, 0.9), 0.0, 0.0), (sub_thump(0.5, 140, 50, 7, 0.9), 0.0, 0.0), (crack(0.06, 0.5), 0.0, 0.0)]
    # ringing pillar: fifth stack with slow shimmer, both sides slightly detuned
    for f, g in ((659.3, 0.5), (987.8, 0.4), (1318.5, 0.3), (1975.5, 0.18)):
        parts.append((pure_tone(f * 0.998, 3.4, 0.08, 0.55, 0.002) * g, 0.12, -0.5))
        parts.append((pure_tone(f * 1.002, 3.4, 0.08, 0.55, 0.002) * g, 0.12, 0.5))
    for i in range(14):
        parts.append((bell(3500 * (1 + i / 9), 0.4, 10, GLASS) * 0.07, 0.2 + i * 0.07, rng.uniform(-0.8, 0.8)))
    L, R = mixdown(4.0, parts)
    L, R = stereo_reverb(L, R, mix=0.4, room=0.9, tail=2.2)
    return finish(L, R, fade=0.8)


def drop_reveal():
    parts = [(reverse_swell(0.7, 300, 8000, 0.35), 0.0, 0.0), (whistle(0.7, 300, 2400, 0.08), 0.0, 0.0)]
    hit = 0.82   # a beat of silence after the suck-in
    parts += [(crack(0.1, 0.7), hit, 0.0), (sub_thump(1.0, 170, 40, 3.5, 1.1), hit, 0.0), (cymbal(2.6, amp=0.3), hit, 0.0),
              (timpani(73.4, 1.5, 0.7), hit, 0.0)]
    for f, pn in ((146.8, 0.0), (220.0, -0.4), (293.7, 0.4), (370.0, -0.2), (440.0, 0.2), (587.3, 0.0)):  # D major
        parts.append((saw_voice(f, 2.2, 0.02, 0.9, cutoff=4500, vib=0.003) * 0.3, hit, pn))
    parts.append((choir((293.7, 370.0, 440.0, 587.3), 3.0, attack=0.25, amp=1.5), hit, 0.0))
    for f, g in ((1174.7, 0.5), (1480.0, 0.4), (1760.0, 0.4), (2349.3, 0.3)):
        parts.append((bell(f, 2.8, 1.6, BELL, -0.003) * g, hit, -0.5))
        parts.append((bell(f, 2.8, 1.6, BELL, 0.003) * g, hit, 0.5))
    for i in range(50):
        parts.append((bell(3000 * 2 ** (((i * 5) % 19) / 12), 0.35, 11, GLASS) * 0.08 * (1 - i / 60), hit + 0.05 + i * 0.035, rng.uniform(-1, 1)))
    L, R = mixdown(4.6, parts)
    L, R = stereo_reverb(L, R, mix=0.36, room=0.9, tail=2.2)
    return finish(L, R, fade=0.8)


def drop_star():
    # meteor: noise + falling whistle panned left -> right
    t = T(0.6)
    n = sosfilt(butter(2, [2500, 9000], "bandpass", fs=SR, output="sos"), rng.normal(0, 1, len(t))) * (t / 0.6) ** 1.5 * 0.35
    f = 5000 * (1200 / 5000) ** (t / 0.6)
    w = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.08 * (t / 0.6)
    met = n + w
    panL = met * np.cos((t / 0.6) * np.pi / 2); panR = met * np.sin((t / 0.6) * np.pi / 2)
    L = np.zeros(int(SR * 3.6)); R = np.zeros(int(SR * 3.6))
    L[:len(panL)] += panL; R[:len(panR)] += panR
    hit = 0.6
    parts = [(sub_thump(0.5, 150, 55, 6, 0.8), hit, 0.0), (crack(0.07, 0.45), hit, 0.0)]
    notes = [1046.5, 1318.5, 1568.0, 2093.0, 2637.0]
    for i, fq in enumerate(notes):
        parts.append((bell(fq, 1.6, 2.6, BELL) * 0.38, hit + i * 0.075, -0.6 + i * 0.3))
    chord = hit + len(notes) * 0.075
    for fq, g in ((1568.0, 0.4), (2093.0, 0.45), (2637.0, 0.35), (3136.0, 0.3)):
        parts.append((bell(fq, 2.4, 1.9, BELL, -0.004) * g, chord, -0.6))
        parts.append((bell(fq, 2.4, 1.9, BELL, 0.004) * g, chord, 0.6))
    for i in range(24):
        parts.append((bell(4200 * (1 + i / 14), 0.3, 14, GLASS) * 0.07, chord + i * 0.03, rng.uniform(-1, 1)))
    L2, R2 = mixdown(3.6, parts)
    L, R = stereo_reverb(L + L2, R + R2, mix=0.34, room=0.88, tail=1.8)
    return finish(L, R, fade=0.6)


def drop_chip():
    # original arpeggio: C - E - G - B - C' - E' then a held C major 9 chord with vibrato
    seq = [523.3, 659.3, 784.0, 987.8, 1046.5, 1318.5]
    parts = []
    for i, f in enumerate(seq):
        parts.append((sq(f, 0.12, 0.25, 6, 0.28), i * 0.065, -0.2 + 0.08 * i))
        parts.append((sq(f / 2, 0.12, 0.5, 8, 0.12), i * 0.065, 0.0))
    held = len(seq) * 0.065 + 0.03
    t = T(1.2)
    for f, d in ((1046.5, 0.25), (1318.5, 0.5), (1568.0, 0.125), (1174.7, 0.5)):
        v = square(2 * np.pi * np.cumsum(f * (1 + 0.006 * np.sin(2 * np.pi * 6 * t))) / SR, d)
        v = sosfilt(butter(2, 7000, "lowpass", fs=SR, output="sos"), v) * np.exp(-t * 1.6) * np.clip((1.2 - t) / 0.1, 0, 1)
        parts.append((v * 0.1, held, rng.uniform(-0.4, 0.4)))
    # noise "sparkle" ticks
    for i in range(6):
        tk = band_noise(0.03, 6000, 12000) * np.exp(-T(0.03) * 80) * 0.15
        parts.append((tk, held + 0.1 + i * 0.09, (-1) ** i * 0.6))
    L, R = mixdown(2.2, parts)
    L, R = stereo_reverb(L, R, mix=0.15, room=0.7, tail=0.6)
    return finish(L, R, fade=0.3)


def drop_coins():
    parts = [(bell(1568.0, 1.6, 2.2, BELL) * 0.6, 0.0, -0.2), (bell(2093.0, 1.6, 2.4, BELL) * 0.5, 0.0, 0.2),
             (crack(0.05, 0.4), 0.0, 0.0), (sub_thump(0.35, 160, 70, 10, 0.5), 0.0, 0.0)]
    CO = [(1.0, 1.0, 1.0), (2.76, 0.6, 1.5), (5.40, 0.35, 2.2), (8.93, 0.2, 3.0)]
    tcur = 0.12
    for i in range(46):
        g = 0.32 * (1 - i / 60)
        parts.append((bell(rng.uniform(2100, 3300), 0.4, 11, CO) * g, tcur, rng.uniform(-0.9, 0.9)))
        parts.append((crack(0.02, 0.25 * g), tcur, rng.uniform(-0.6, 0.6)))
        tcur += rng.uniform(0.015, 0.045)
    parts.append((bell(3136.0, 1.4, 2.6, BELL) * 0.45, tcur + 0.05, 0.0))   # the "ding" on top
    L, R = mixdown(3.4, parts)
    L, R = stereo_reverb(L, R, mix=0.25, room=0.82, tail=1.2)
    return finish(L, R, fade=0.5)


def drop_synth():
    t = T(1.2)
    f = 55 + 140 * np.exp(-t * 9)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = sawtooth(ph) * 0.5 + np.sin(ph) * 0.7
    # filter sweep down (the "whomp")
    out = np.zeros_like(body)
    blk = 256
    for i in range(0, len(t), blk):
        c = 200 + 4000 * np.exp(-(i / SR) * 7)
        out[i:i + blk] = sosfilt(butter(2, c, "lowpass", fs=SR, output="sos"), body[i:i + blk])
    whomp = out * np.minimum(1, t / 0.004) * np.exp(-t * 2.2)
    parts = [(riser(0.25, 800, 8000, 0.18), 0.0, 0.0), (whomp * 0.9, 0.25, 0.0), (crack(0.06, 0.45), 0.25, 0.0)]
    for i, fq in enumerate((1318.5, 1975.5, 2637.0)):   # bright pluck on top
        parts.append((saw_voice(fq, 0.5, 0.003, 9, cutoff=6000) * 0.25, 0.25 + i * 0.06, (-1) ** i * 0.4))
    for i in range(16):
        parts.append((bell(3800 * (1 + i / 12), 0.3, 13, GLASS) * 0.06, 0.32 + i * 0.03, rng.uniform(-1, 1)))
    L, R = mixdown(2.8, parts)
    L, R = stereo_reverb(L, R, mix=0.28, room=0.84, tail=1.2)
    return finish(L, R, fade=0.5)


SOUNDS = {"drop_beam": drop_beam, "drop_reveal": drop_reveal, "drop_star": drop_star,
          "drop_chip": drop_chip, "drop_coins": drop_coins, "drop_synth": drop_synth}

if __name__ == "__main__":
    out, prev = sys.argv[1], sys.argv[2]
    for name, fn in SOUNDS.items():
        L, R = fn()
        hp = butter(2, 28, "highpass", fs=SR, output="sos")   # no DC drift / sub rumble in the tail
        L, R = sosfilt(hp, L), sosfilt(hp, R)
        n = int(SR * 0.05); w = np.ones(len(L)); w[-n:] = np.linspace(1, 0, n); L *= w; R *= w
        g = 0.891 / max(np.abs(L).max(), np.abs(R).max()); L, R = L * g, R * g
        wav = f"/home/claude/sfx/{name}.wav"
        wavfile.write(wav, SR, (np.stack([L, R], axis=1) * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", f"{out}/{name}.ogg"], check=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libmp3lame", "-b:a", "160k", f"{prev}/{name}.mp3"], check=True)
        print(f"{name:12s} {len(L) / SR:.2f}s")
