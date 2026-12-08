"""Forgewise 1.0.69 drop sounds, synthesized from scratch (no samples).

  fw_bellstrike.ogg       tier 1: low thump + bright bell, a fifth above resolves ~0.3s later, long shimmer
  fw_bellstrike_rise.ogg  tier 1 with a 0.3s rising swell before the strike (anticipation beat)
  fw_arpeggio.ogg         epic: three quick glassy notes up a major chord + sparkle (~1s)
  fw_chime.ogg            rare: one clean bell note, short (~0.4s)
"""
import numpy as np, subprocess, os, sys
from scipy.io import wavfile

SR = 44100
rng = np.random.default_rng(7)
OUT = sys.argv[1] if len(sys.argv) > 1 else "."


def t(sec):
    return np.arange(int(sec * SR)) / SR


def env(n, attack, decay):
    x = np.arange(n) / SR
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x / decay)


# Bell: inharmonic partials (struck-bar ratios), higher ones die faster
BELL = [(1.0, 1.0, 1.0), (2.0, 0.55, 0.6), (2.76, 0.45, 0.45), (4.07, 0.25, 0.3), (5.4, 0.18, 0.22), (8.93, 0.08, 0.12)]


def bell(f0, sec, decay, bright=1.0, detune=0.8):
    x = t(sec)
    out = np.zeros_like(x)
    for ratio, amp, dk in BELL:
        f = f0 * ratio
        if f > 16000:
            continue
        a = amp * (bright if ratio > 2 else 1.0)
        # slight detune between two copies = the slow beating real bells have
        tone = np.sin(2 * np.pi * f * x) + 0.6 * np.sin(2 * np.pi * (f + detune) * x + 1.3)
        out += a * tone * env(len(x), 0.002, decay * dk)
    return out


def glass(f0, sec, decay):
    x = t(sec)
    tone = np.sin(2 * np.pi * f0 * x) + 0.35 * np.sin(2 * np.pi * 2 * f0 * x) + 0.12 * np.sin(2 * np.pi * 3.01 * f0 * x)
    return tone * env(len(x), 0.003, decay)


def thump(sec=0.5):
    x = t(sec)
    f = 95 * np.exp(-x / 0.08) + 45          # pitch drops: weight
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * env(len(x), 0.002, 0.16)
    click = rng.standard_normal(len(x)) * env(len(x), 0.0005, 0.006) * 0.4
    return body + click


def sparkle(sec, density, lo=4000, hi=11000, decay=0.05, fade=None):
    x = t(sec)
    out = np.zeros_like(x)
    n = int(density * sec)
    for _ in range(n):
        at = rng.uniform(0, sec * 0.85)
        f = rng.uniform(lo, hi)
        d = int(0.25 * SR)
        s = int(at * SR)
        seg = np.sin(2 * np.pi * f * t(d / SR)) * env(d, 0.001, decay) * rng.uniform(0.3, 1)
        e = min(len(out), s + d)
        out[s:e] += seg[: e - s]
    if fade:
        out *= np.exp(-x / fade)
    tail = int(0.2 * SR)
    out[-tail:] *= np.linspace(1, 0, tail)   # no click where the layer ends
    return out


def riser(sec=0.32):
    x = t(sec)
    f = 300 * (6 ** (x / sec))                # 300 Hz -> 1800 Hz sweep
    ph = 2 * np.pi * np.cumsum(f) / SR
    noise = rng.standard_normal(len(x))
    # crude band-pass on the noise: difference of two smoothings
    k1, k2 = np.ones(9) / 9, np.ones(41) / 41
    air = np.convolve(noise, k1, "same") - np.convolve(noise, k2, "same")
    shape = (x / sec) ** 2.2
    return (0.6 * np.sin(ph) + 0.25 * air) * shape


def mix(total, parts):
    out = np.zeros(int(total * SR))
    for at, sig, gain in parts:
        s = int(at * SR)
        sig = sig.copy()
        tail = min(len(sig), int(0.25 * SR))
        sig[-tail:] *= np.linspace(1, 0, tail)  # every layer fades out: no clicks
        e = min(len(out), s + len(sig))
        out[s:e] += gain * sig[: e - s]
    return out


def stereo(sig, width=0.004):
    d = int(width * SR)
    r = np.concatenate([np.zeros(d), sig[:-d]])
    return np.stack([sig, 0.85 * sig + 0.15 * r], axis=1)


def reverb(sig, wet=0.25):
    # a few feedback-free taps = small, bright hall tail
    out = sig.copy()
    for ms, g in [(37, 0.5), (53, 0.42), (71, 0.35), (97, 0.28), (131, 0.2), (173, 0.14), (229, 0.1)]:
        d = int(ms / 1000 * SR)
        out[d:] += wet * g * sig[:-d]
    return out


def finish(sig, name, peak_db=-0.8):
    sig = reverb(sig)
    n = len(sig)
    fade = int(0.45 * SR)                    # long, curved fade so nothing gets cut off
    sig[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    sig = sig / np.max(np.abs(sig)) * (10 ** (peak_db / 20))
    st = stereo(sig)
    st = st / np.max(np.abs(st)) * (10 ** (peak_db / 20))
    wav = os.path.join(OUT, name + ".wav")
    wavfile.write(wav, SR, (st * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(wav)


# --- tier 1: Bell Strike -----------------------------------------------------
C5, G5 = 523.25, 783.99


def bell_strike(pre=0.0):
    parts = []
    if pre:
        parts.append((0.0, riser(pre), 0.35))
    parts += [
        (pre, thump(), 0.9),
        (pre, bell(C5, 3.4, 1.6), 0.55),
        (pre + 0.3, bell(G5, 3.1, 1.5, bright=1.2), 0.5),
        (pre + 0.3, bell(G5 * 2, 2.0, 0.9, bright=0.8), 0.12),
        (pre + 0.05, sparkle(2.2, 26, fade=0.9), 0.08),
    ]
    return mix(pre + 3.4, parts)


finish(bell_strike(), "fw_bellstrike")
finish(bell_strike(0.32), "fw_bellstrike_rise")

# --- epic: Rising Arpeggio (E major: E5 G#5 B5 -> E6) ------------------------
notes = [659.25, 830.61, 987.77, 1318.51]
parts = []
for i, f in enumerate(notes):
    at = i * 0.085
    parts.append((at, glass(f, 1.6 - at, 0.18 if i < 3 else 0.42), 0.5 if i < 3 else 0.6))
parts.append((0.26, sparkle(0.75, 40, lo=5000, hi=12000, decay=0.03, fade=0.35), 0.12))
finish(mix(1.6, parts), "fw_arpeggio", peak_db=-3.5)

# --- rare: Clean Chime (A5, no long tail) -------------------------------------
finish(mix(0.7, [(0.0, bell(880.0, 0.7, 0.22, bright=0.7, detune=0.0), 1.0)]), "fw_chime")
print("ok")
