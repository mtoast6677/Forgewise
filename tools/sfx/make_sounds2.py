"""Original drop sounds for WoW for Dummies, v2 (synthesized from scratch, stereo).

Recipe for a "big drop" sound:
  1. anticipation  - short rising whoosh/riser so the hit lands as a payoff
  2. impact        - sharp transient crack + sub-bass thump (weight, punch)
  3. bright core   - stacked bell/chime partials in a major chord (cuts through combat)
  4. width & tail  - stereo detune/chorus + reverb tail (feels big, not tinny)
Rares use the same language, smaller and shorter.
"""
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
rng = np.random.default_rng(11)


def T(sec):
    return np.arange(int(SR * sec)) / SR


def place(dst, src, start):
    s = int(SR * start)
    n = min(len(src), len(dst) - s)
    if n > 0:
        dst[s:s + n] += src[:n]


def env(t, attack, decay, sec=None, release=0.12):
    e = np.minimum(1, t / max(attack, 1e-4)) * np.exp(-t * decay)
    if sec:
        e *= np.clip((sec - t) / release, 0, 1)
    return e


def bell(f0, sec, decay, partials, detune=0.0):
    t = T(sec)
    y = np.zeros_like(t)
    for ratio, amp, dm in partials:
        f = f0 * ratio * (1 + detune)
        if f < SR / 2.3:
            y += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t * decay * dm)
    return y * env(t, 0.0015, 0, sec)


BELL = [(1.0, 1.0, 1.0), (2.0, 0.6, 1.3), (2.76, 0.42, 1.7), (4.07, 0.26, 2.3),
        (5.40, 0.18, 2.9), (6.98, 0.10, 3.6), (8.93, 0.06, 4.4)]
GLASS = [(1.0, 1.0, 1.0), (2.32, 0.45, 1.9), (4.25, 0.22, 2.8), (6.63, 0.10, 3.8)]
GONG = [(1.0, 1.0, 1.0), (1.47, 0.7, 1.2), (2.09, 0.55, 1.5), (2.56, 0.4, 1.9), (3.18, 0.3, 2.3),
        (4.11, 0.2, 2.9), (5.4, 0.12, 3.5)]


def band_noise(sec, lo, hi, order=4):
    n = rng.normal(0, 1, int(SR * sec))
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), n)


def sub_thump(sec=0.5, f_hi=140, f_lo=48, decay=7.0, amp=0.9):
    t = T(sec)
    f = f_lo + (f_hi - f_lo) * np.exp(-t * 22)
    phase = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(phase) * env(t, 0.003, decay, sec) * amp


def crack(sec=0.08, amp=0.6):
    t = T(sec)
    return band_noise(sec, 2500, 14000) * np.exp(-t * 70) * amp


def riser(sec=0.28, lo=900, hi=7000, amp=0.18):
    """Filtered-noise whoosh rising in pitch and level, ending at the impact."""
    t = T(sec)
    n = rng.normal(0, 1, len(t))
    out = np.zeros_like(t)
    blk = 256
    for i in range(0, len(t), blk):
        c = lo * (hi / lo) ** (i / len(t))
        sos = butter(2, [c * 0.7, min(c * 1.4, SR / 2.2)], "bandpass", fs=SR, output="sos")
        out[i:i + blk] = sosfilt(sos, n[i:i + blk])
    shape = (t / sec) ** 2.2
    return out * shape * amp


def stereo_reverb(L, R, mix, room, tail=1.6):
    pad = np.zeros(int(SR * tail))
    L = np.concatenate([L, pad]); R = np.concatenate([R, pad])

    def comb(x, d, g):
        a = np.zeros(d + 1); a[0] = 1; a[d] = -g
        return lfilter([1.0], a, x)

    def allpass(x, d, g):
        b = np.zeros(d + 1); b[0] = -g; b[d] = 1
        a = np.zeros(d + 1); a[0] = 1; a[d] = -g
        return lfilter(b, a, x)

    def wet(x, delays, aps):
        w = sum(comb(x, d, room) for d in delays) / len(delays)
        for d in aps:
            w = allpass(w, d, 0.5)
        # darken the tail a little
        return sosfilt(butter(1, 9000, "lowpass", fs=SR, output="sos"), w)

    m = (L + R) / 2
    wl = wet(m, (1557, 1617, 1491, 1422, 1277, 1356), (225, 556))
    wr = wet(m, (1580, 1640, 1514, 1445, 1300, 1379), (248, 579))
    return (1 - mix) * L + mix * wl, (1 - mix) * R + mix * wr


def finish(L, R, peak_db=-1.0, fade=0.35):
    out = []
    for x in (L, R):
        x = x - np.mean(x)
        out.append(x)
    L, R = out
    n = int(SR * fade)
    w = np.ones(len(L)); w[-n:] = np.linspace(1, 0, n) ** 2
    L *= w; R *= w
    m = np.maximum(np.abs(L), np.abs(R))
    thr = 10 ** (-68 / 20) * m.max()
    last = np.nonzero(m > thr)[0][-1] + int(SR * 0.04)
    L, R = L[:last], R[:last]
    g = 10 ** (peak_db / 20) / max(np.abs(L).max(), np.abs(R).max())
    # gentle soft-clip glue so the transient is loud without hard clipping
    L = np.tanh(L * g * 1.25) / np.tanh(1.25)
    R = np.tanh(R * g * 1.25) / np.tanh(1.25)
    g2 = 10 ** (peak_db / 20) / max(np.abs(L).max(), np.abs(R).max())
    return L * g2, R * g2


def pan(x, p):
    """p in [-1,1] -> (L,R) equal power."""
    a = (p + 1) * np.pi / 4
    return x * np.cos(a), x * np.sin(a)


def mixdown(total, parts):
    L = np.zeros(int(SR * total)); R = np.zeros(int(SR * total))
    for sig, start, p in parts:
        l, r = pan(sig, p)
        place(L, l, start); place(R, r, start)
    return L, R


# ------------------------------------------------------------------ epic
def epic_radiant():
    """Riser -> crack + sub thump -> bright major bell chord with sparkle -> wide shimmer tail."""
    hit = 0.26
    parts = [(riser(0.26), 0.0, 0.0)]
    parts += [(crack(0.09, 0.55), hit, 0.0), (sub_thump(0.6, 150, 46, 6.0, 0.95), hit, 0.0)]
    # major chord in bells, each voice doubled with slight detune L/R for width
    for f, g, dt in ((1046.5, 0.70, 0.0), (1318.5, 0.55, 0.012), (1568.0, 0.55, 0.024), (2093.0, 0.40, 0.04)):
        parts.append((bell(f, 2.6, 2.0, BELL, -0.0025) * g, hit + dt, -0.45))
        parts.append((bell(f, 2.6, 2.0, BELL, +0.0025) * g, hit + dt, +0.45))
    # sparkle cascade rising after the hit
    for i in range(26):
        st = hit + 0.03 + i * 0.022 + rng.uniform(-0.005, 0.005)
        f = 3500 * (1 + i / 18) * rng.uniform(0.97, 1.03)
        parts.append((bell(f, 0.3, 15, GLASS) * 0.11 * (1 - i / 32), st, rng.uniform(-0.9, 0.9)))
    L, R = mixdown(3.0, parts)
    L, R = stereo_reverb(L, R, mix=0.34, room=0.87)
    return finish(L, R, fade=0.45)


def epic_gong():
    """Big temple gong: deep inharmonic body + bright bell strike on top, long tail."""
    hit = 0.18
    parts = [(riser(0.18, 400, 3000, 0.12), 0.0, 0.0)]
    parts += [(sub_thump(0.9, 110, 38, 3.5, 1.0), hit, 0.0), (crack(0.07, 0.35), hit, 0.0)]
    parts += [(bell(98.0, 3.2, 0.9, GONG, -0.002) * 0.8, hit, -0.3), (bell(98.0, 3.2, 0.9, GONG, 0.002) * 0.8, hit, 0.3)]
    for f, g in ((784.0, 0.55), (1174.7, 0.45), (1568.0, 0.35)):
        parts.append((bell(f, 2.6, 1.8, BELL) * g, hit + 0.01, rng.uniform(-0.6, 0.6)))
    L, R = mixdown(3.4, parts)
    L, R = stereo_reverb(L, R, mix=0.38, room=0.9, tail=2.0)
    return finish(L, R, fade=0.6)


def epic_starfall():
    """Fast rising arpeggio of glass tones landing on a bright chord with an impact."""
    notes = [523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0]
    parts = []
    for i, f in enumerate(notes):
        parts.append((bell(f * 2, 0.9, 5.5, GLASS) * 0.35, i * 0.045, -0.8 + i * 0.27))
    hit = len(notes) * 0.045
    parts += [(crack(0.08, 0.45), hit, 0.0), (sub_thump(0.5, 160, 52, 6.5, 0.85), hit, 0.0)]
    for f, g in ((2093.0, 0.6), (2637.0, 0.45), (3136.0, 0.4)):
        parts.append((bell(f, 2.2, 2.4, BELL, -0.003) * g, hit, -0.5))
        parts.append((bell(f, 2.2, 2.4, BELL, 0.003) * g, hit, 0.5))
    L, R = mixdown(2.8, parts)
    L, R = stereo_reverb(L, R, mix=0.33, room=0.86)
    return finish(L, R, fade=0.4)


# ------------------------------------------------------------------ rare
def rare_silver():
    """Punchy two-note clink with a small thump: the rare cousin of Radiant Bell."""
    parts = [(crack(0.05, 0.5), 0.0, -0.1), (crack(0.05, 0.5), 0.085, 0.1),
             (sub_thump(0.25, 180, 70, 14, 0.45), 0.0, 0.0)]
    CL = [(1.0, 1.0, 1.0), (2.41, 0.5, 1.6), (3.93, 0.3, 2.4), (5.62, 0.18, 3.2)]
    parts += [(bell(1318.5, 1.0, 4.6, CL) * 0.85, 0.0, -0.3), (bell(1975.5, 1.0, 5.0, CL) * 0.8, 0.085, 0.3)]
    L, R = mixdown(1.4, parts)
    L, R = stereo_reverb(L, R, mix=0.2, room=0.8, tail=0.9)
    return finish(L, R, fade=0.25)


def rare_crystal():
    """Single glassy chime with a short shimmer."""
    parts = [(crack(0.04, 0.3), 0.0, 0.0)]
    parts += [(bell(1760.0, 1.4, 3.2, GLASS, -0.003) * 0.7, 0.0, -0.4), (bell(1760.0, 1.4, 3.2, GLASS, 0.003) * 0.7, 0.0, 0.4)]
    parts += [(bell(2637.0, 1.0, 4.5, GLASS) * 0.35, 0.02, 0.0)]
    for i in range(8):
        parts.append((bell(4200 * (1 + i / 10), 0.25, 18, GLASS) * 0.07, 0.03 + i * 0.025, rng.uniform(-0.8, 0.8)))
    L, R = mixdown(1.6, parts)
    L, R = stereo_reverb(L, R, mix=0.25, room=0.82, tail=1.0)
    return finish(L, R, fade=0.3)


def rare_coin():
    """A coin landing: three quick metallic bounces, each softer and closer together."""
    CO = [(1.0, 1.0, 1.0), (2.76, 0.6, 1.5), (5.40, 0.35, 2.2), (8.93, 0.2, 3.0)]
    parts = []
    for i, (st, g) in enumerate(((0.0, 1.0), (0.12, 0.6), (0.2, 0.38), (0.25, 0.22))):
        parts.append((crack(0.03, 0.4 * g), st, 0.0))
        parts.append((bell(2349.3, 0.7, 7.0, CO) * 0.7 * g, st, (-1) ** i * 0.25))
    L, R = mixdown(1.1, parts)
    L, R = stereo_reverb(L, R, mix=0.15, room=0.75, tail=0.6)
    return finish(L, R, fade=0.2)


SOUNDS = {
    "epic_radiant": epic_radiant, "epic_gong": epic_gong, "epic_starfall": epic_starfall,
    "rare_silver": rare_silver, "rare_crystal": rare_crystal, "rare_coin": rare_coin,
}

if __name__ == "__main__":
    out = sys.argv[1]
    for name, fn in SOUNDS.items():
        L, R = fn()
        wav = f"/home/claude/sfx/{name}.wav"
        st = np.stack([L, R], axis=1)
        wavfile.write(wav, SR, (st * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                        f"{out}/{name}.ogg"], check=True)
        print(f"{name:14s} {len(L) / SR:.2f}s")
