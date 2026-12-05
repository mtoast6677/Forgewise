"""Forgewise v3 sounds: streak fanfares and the tier 1 ("jackpot") drop.

Built from scratch with the same toolkit as make_sounds2 (bells, riser, sub thump,
reverb), plus brass/choir voices made from filtered saw stacks.

  streak_lucky   - riser, pickup hit, then a bright brass + bell "ta-DA!" with sparkle and a cymbal swell
  streak_unlucky - three heavy descending minor hits ("dun, dun, DUNNN") with timpani and a sinking wobble
  jackpot        - long build (riser, rumble, rising whistle) into a huge impact (sub boom, crash, gong +
                   bell chord), then a swelling choir, a second higher bell strike, a crystal cascade and
                   a long cathedral tail. Meant to be unmistakable, like a mirror drop in PoE.
"""
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, sawtooth

from make_sounds2 import (SR, T, bell, BELL, GLASS, GONG, band_noise, sub_thump, crack, riser,
                          stereo_reverb, finish, mixdown, env)

rng = np.random.default_rng(23)


def saw_voice(f, sec, attack=0.02, decay=0.0, detune=(-0.006, 0.0, 0.006), cutoff=3000, vib=0.0, glide=None):
    """A brass-ish voice: detuned saws, low-passed, with a little vibrato. glide = (from_ratio, time)."""
    t = T(sec)
    ratio = np.ones_like(t)
    if glide:
        r0, gt = glide
        ratio = 1 + (r0 - 1) * np.exp(-t / max(gt, 1e-3))
    y = np.zeros_like(t)
    for d in detune:
        fr = f * (1 + d) * ratio * (1 + vib * np.sin(2 * np.pi * 5.2 * t))
        ph = 2 * np.pi * np.cumsum(fr) / SR
        y += sawtooth(ph + rng.uniform(0, 6.28))
    y /= len(detune)
    # brightness opens with the attack (brass "blat")
    lp = sosfilt(butter(2, min(cutoff, SR / 2.3), "lowpass", fs=SR, output="sos"), y)
    lp2 = sosfilt(butter(2, min(cutoff * 0.35, SR / 2.3), "lowpass", fs=SR, output="sos"), y)
    open_ = np.clip(t / max(attack * 3, 1e-3), 0, 1)
    y = lp2 * (1 - open_ * 0.6) + lp * open_ * 0.6
    e = np.minimum(1, t / max(attack, 1e-4))
    if decay:
        e *= np.exp(-t * decay)
    rel = np.clip((sec - t) / 0.25, 0, 1)
    return y * e * rel


def choir(freqs, sec, attack=0.6, amp=0.5):
    """An 'ah' choir pad: saw stack through vowel formants, slow swell."""
    t = T(sec)
    y = np.zeros_like(t)
    for f in freqs:
        for d in (-0.008, -0.003, 0.003, 0.008):
            ph = 2 * np.pi * np.cumsum(f * (1 + d) * (1 + 0.004 * np.sin(2 * np.pi * rng.uniform(4.5, 6) * t))) / SR
            y += sawtooth(ph + rng.uniform(0, 6.28))
    form = np.zeros_like(y)
    for fc, bw, g in ((800, 160, 1.0), (1150, 180, 0.6), (2900, 300, 0.25), (3300, 300, 0.15)):
        form += g * sosfilt(butter(2, [fc - bw / 2, fc + bw / 2], "bandpass", fs=SR, output="sos"), y)
    e = np.clip(t / attack, 0, 1) ** 1.5 * np.clip((sec - t) / 1.0, 0, 1)
    return form * e * amp / len(freqs)


def cymbal(sec, swell=False, amp=0.3):
    t = T(sec)
    n = sosfilt(butter(4, 5000, "highpass", fs=SR, output="sos"), rng.normal(0, 1, len(t)))
    if swell:   # reverse-cymbal style build
        e = (t / sec) ** 3
    else:
        e = np.exp(-t * 1.6) * np.minimum(1, t / 0.002)
    e *= np.clip((sec - t) / min(0.5, sec / 3), 0, 1)   # taper the end: no click
    return n * e * amp


def timpani(f, sec=1.2, amp=0.8):
    t = T(sec)
    fr = f * (1 + 0.15 * np.exp(-t * 30))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    body = np.sin(ph) + 0.4 * np.sin(1.5 * ph) + 0.2 * np.sin(2 * ph)
    head = band_noise(sec, 150, 900) * np.exp(-t * 25) * 0.6
    return (body * np.exp(-t * 3.2) + head) * np.minimum(1, t / 0.002) * amp


def whistle(sec, f0, f1, amp=0.12):
    t = T(sec)
    f = f0 * (f1 / f0) ** (t / sec)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * (t / sec) ** 2 * amp


def rumble(sec, amp=0.5):
    t = T(sec)
    n = sosfilt(butter(4, 90, "lowpass", fs=SR, output="sos"), rng.normal(0, 1, len(t)))
    return n / (np.abs(n).max() + 1e-9) * (t / sec) ** 2 * amp


# ------------------------------------------------------------------ lucky streak
def streak_lucky():
    parts = [(riser(0.42, 700, 9000, 0.22), 0.0, 0.0), (cymbal(0.42, swell=True, amp=0.18), 0.0, 0.0)]
    # pickup "ta" (short brass + bell)
    p = 0.42
    for f in (523.3, 659.3, 784.0):
        parts.append((saw_voice(f, 0.16, 0.01, 6, cutoff=4200) * 0.35, p, rng.uniform(-0.3, 0.3)))
    parts.append((bell(1568.0, 0.4, 7, BELL) * 0.4, p, 0.0))
    # "DA!" big chord, a fourth higher (F major -> resolve feel), held
    hit = p + 0.2
    parts += [(crack(0.1, 0.6), hit, 0.0), (sub_thump(0.7, 160, 45, 5.0, 1.0), hit, 0.0),
              (cymbal(2.2, amp=0.22), hit, 0.0), (timpani(87.3, 1.2, 0.5), hit, 0.0)]
    for f, pn in ((349.2, -0.5), (440.0, 0.5), (523.3, -0.2), (698.5, 0.2), (880.0, 0.0)):
        parts.append((saw_voice(f, 1.6, 0.03, 1.2, cutoff=5000, vib=0.003) * 0.32, hit, pn))
    for f, g in ((1396.9, 0.6), (1760.0, 0.5), (2093.0, 0.45), (2793.8, 0.3)):
        parts.append((bell(f, 2.4, 2.0, BELL, -0.003) * g, hit + 0.01, -0.5))
        parts.append((bell(f, 2.4, 2.0, BELL, +0.003) * g, hit + 0.01, 0.5))
    # sparkle shower
    for i in range(40):
        st = hit + 0.05 + i * 0.028 + rng.uniform(-0.008, 0.008)
        f = 3000 * (1 + (i % 13) / 9) * rng.uniform(0.96, 1.04)
        parts.append((bell(f, 0.3, 14, GLASS) * 0.1 * (1 - i / 48), st, rng.uniform(-0.95, 0.95)))
    L, R = mixdown(3.6, parts)
    L, R = stereo_reverb(L, R, mix=0.32, room=0.88, tail=1.8)
    return finish(L, R, fade=0.5)


# ------------------------------------------------------------------ unlucky streak
def streak_unlucky():
    parts = []
    # dun ... dun ... DUNNN (G minor, sinking)
    hits = ((0.0, 98.0, 0.55, 0.45), (0.38, 92.5, 0.55, 0.45), (0.80, 87.3, 1.0, 2.2))
    for st, f, g, ln in hits:
        parts.append((timpani(f, 1.4 if ln > 1 else 0.6, 0.9 * g), st, 0.0))
        parts.append((sub_thump(0.6 if ln > 1 else 0.35, 120, 38, 4.0, 0.9 * g), st, 0.0))
        for mul, pn in ((1.0, -0.4), (1.189, 0.4), (1.498, 0.0), (2.0, -0.1)):  # minor triad + octave
            parts.append((saw_voice(f * 2 * mul, ln, 0.02, 0.9 if ln > 1 else 5, cutoff=2400, vib=0.006,
                                    glide=(1.0, 1.0) if ln < 1 else None) * 0.33 * g, st, pn))
    # last chord sinks a half step and wobbles (the "oh no")
    last = 0.8
    for mul, pn in ((2.0, -0.3), (2.378, 0.3)):
        v = saw_voice(87.3 * mul, 2.0, 0.3, 0.8, cutoff=1800, vib=0.02, glide=(1.06, 0.9))
        parts.append((v * 0.25, last + 0.35, pn))
    parts.append((crack(0.08, 0.35), last, 0.0))
    # dissonant bell (tritone) for a sour edge
    parts.append((bell(370.0, 2.0, 1.6, GONG) * 0.35, last, -0.3))
    parts.append((bell(523.3, 2.0, 1.8, BELL) * 0.25, last + 0.02, 0.3))
    parts.append((rumble(0.8, 0.4), 0.0, 0.0))
    L, R = mixdown(3.4, parts)
    L, R = stereo_reverb(L, R, mix=0.36, room=0.9, tail=2.0)
    return finish(L, R, fade=0.6)


# ------------------------------------------------------------------ tier 1 drop
def jackpot():
    build = 1.15
    parts = [(riser(build, 300, 12000, 0.26), 0.0, 0.0), (cymbal(build, swell=True, amp=0.28), 0.0, 0.0),
             (rumble(build, 0.7), 0.0, 0.0), (whistle(build, 400, 3200, 0.10), 0.0, -0.3),
             (whistle(build, 600, 4800, 0.07), 0.0, 0.3)]
    # heartbeat taps accelerating into the hit
    for st in (0.30, 0.62, 0.84, 0.98, 1.07):
        parts.append((sub_thump(0.18, 120, 60, 18, 0.35), st, 0.0))
    hit = build
    # THE impact
    parts += [(crack(0.14, 0.9), hit, 0.0), (sub_thump(1.6, 180, 30, 1.8, 1.3), hit, 0.0),
              (cymbal(3.5, amp=0.45), hit, 0.0), (timpani(65.4, 2.0, 0.9), hit, 0.0)]
    parts += [(bell(65.4, 5.0, 0.45, GONG, -0.002) * 0.9, hit, -0.35),
              (bell(65.4, 5.0, 0.45, GONG, 0.002) * 0.9, hit, 0.35)]
    # bell chord (C major, wide)
    for f, g in ((523.3, 0.6), (659.3, 0.5), (784.0, 0.5), (1046.5, 0.55), (1568.0, 0.4), (2093.0, 0.35)):
        parts.append((bell(f, 4.5, 1.1, BELL, -0.003) * g, hit + 0.005, -0.6))
        parts.append((bell(f, 4.5, 1.1, BELL, +0.003) * g, hit + 0.005, 0.6))
    # brass stab under it
    for f, pn in ((130.8, 0.0), (196.0, -0.4), (261.6, 0.4), (329.6, -0.2), (392.0, 0.2)):
        parts.append((saw_voice(f, 2.4, 0.02, 0.7, cutoff=3500, vib=0.003) * 0.32, hit, pn))
    # choir swells in
    parts.append((choir((261.6, 329.6, 392.0, 523.3), 4.6, attack=0.9, amp=1.6), hit + 0.05, 0.0))
    # second, higher strike: "ding ... DING"
    hit2 = hit + 0.62
    parts += [(crack(0.06, 0.4), hit2, 0.0), (sub_thump(0.6, 200, 60, 6.0, 0.5), hit2, 0.0)]
    for f, g in ((2093.0, 0.55), (2637.0, 0.45), (3136.0, 0.4), (4186.0, 0.3)):
        parts.append((bell(f, 3.2, 1.6, BELL, -0.004) * g, hit2, -0.7))
        parts.append((bell(f, 3.2, 1.6, BELL, +0.004) * g, hit2, 0.7))
    # crystal cascade (glass shower falling and rising)
    for i in range(90):
        st = hit + 0.08 + i * 0.03 + rng.uniform(-0.01, 0.01)
        f = 2600 * 2 ** (((i * 7) % 24) / 12) * rng.uniform(0.98, 1.02)
        parts.append((bell(f, 0.45, 9, GLASS) * 0.09 * (1 - i / 110), st, rng.uniform(-1, 1)))
    L, R = mixdown(7.8, parts)
    L, R = stereo_reverb(L, R, mix=0.42, room=0.93, tail=3.0)
    return finish(L, R, fade=1.0)


SOUNDS = {"streak_lucky": streak_lucky, "streak_unlucky": streak_unlucky, "jackpot": jackpot}

if __name__ == "__main__":
    out = sys.argv[1]
    prev = sys.argv[2] if len(sys.argv) > 2 else None
    for name, fn in SOUNDS.items():
        L, R = fn()
        wav = f"/home/claude/sfx/{name}.wav"
        st = np.stack([L, R], axis=1)
        wavfile.write(wav, SR, (st * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                        f"{out}/{name}.ogg"], check=True)
        if prev:
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libmp3lame", "-b:a", "160k",
                            f"{prev}/{name}.mp3"], check=True)
        print(f"{name:16s} {len(L) / SR:.2f}s")
