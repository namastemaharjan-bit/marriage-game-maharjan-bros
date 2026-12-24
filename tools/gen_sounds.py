#!/usr/bin/env python3
"""Synthesises the game's sound effects (no external assets needed).

Card sounds are papery flicks: band-passed noise whose centre frequency
sweeps downward (the "swish"), a short bright transient (the "snap"), and a
soft exponential decay. No harsh clicks, no clipping.

Run from the project root:  python3 tools/gen_sounds.py
Output: assets/sounds/*.wav
"""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
random.seed(7)


def write_wav(name, samples):
    path = os.path.join(OUT, name)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples)
        w.writeframes(data)


def smooth_env(n, attack=0.004, decay=0.08):
    """Raised-cosine attack, exponential decay, fade-out to silence."""
    a = max(1, int(attack * SR))
    tail = max(1, int(0.02 * SR))
    out = []
    for i in range(n):
        if i < a:
            env = 0.5 - 0.5 * math.cos(math.pi * i / a)
        else:
            env = math.exp(-(i - a) / (decay * SR))
        if i > n - tail:
            env *= (n - i) / tail
        out.append(env)
    return out


def bandpass_sweep(noise, centre_start, centre_end, q=0.8):
    """Band-pass whose centre slides from start to end over the buffer."""
    qq = 1.0 / q
    low = band = 0.0
    out = []
    n = max(1, len(noise))
    for i, x in enumerate(noise):
        t = i / n
        fc = centre_start + (centre_end - centre_start) * t
        f = 2.0 * math.sin(math.pi * fc / SR)
        high = x - low - qq * band
        band += f * high
        low += f * band
        out.append(band)
    return out


def normalize(samples, peak=0.6):
    m = max(1e-9, max(abs(s) for s in samples))
    return [s * peak / m for s in samples]


def soft_clip(samples):
    return [math.tanh(1.3 * s) / math.tanh(1.3) for s in samples]


def card_flick(duration=0.16, centre=2600.0, amp=1.0, decay=0.05):
    """One card: papery swish plus a tiny bright snap."""
    n = int(duration * SR)
    noise = [random.uniform(-1, 1) for _ in range(n)]
    swish = bandpass_sweep(noise, centre * 1.5, centre * 0.55)
    snap = bandpass_sweep(noise, centre * 2.1, centre * 1.7, q=1.6)
    env_swish = smooth_env(n, 0.003, decay)
    env_snap = smooth_env(n, 0.0006, decay * 0.22)
    out = [swish[i] * env_swish[i] + snap[i] * env_snap[i] * 0.35 for i in range(n)]
    return normalize(soft_clip(out), 0.5 * amp)


def shuffle(duration=0.9, flicks=16):
    """Overlapping soft flicks over a quiet brushed bed."""
    n = int(duration * SR)
    out = [0.0] * n
    for _ in range(flicks):
        t = random.uniform(0.0, duration - 0.18)
        flick = card_flick(0.17, centre=random.uniform(1900, 3300), amp=random.uniform(0.3, 0.6))
        start = int(t * SR)
        for i, s in enumerate(flick):
            if start + i < n:
                out[start + i] += s
    bed_noise = [random.uniform(-1, 1) for _ in range(n)]
    bed = bandpass_sweep(bed_noise, 1200.0, 700.0, q=0.6)
    bed_env = smooth_env(n, 0.06, 0.35)
    out = [out[i] + bed[i] * bed_env[i] * 0.1 for i in range(n)]
    return normalize(out, 0.45)


def tone(freq, duration, attack=0.012, decay=0.4, amp=0.3, harmonics=(1.0, 0.18, 0.06)):
    """A soft bell-like tone with a gentle attack."""
    n = int(duration * SR)
    a = max(1, int(attack * SR))
    out = []
    for i in range(n):
        env = (0.5 - 0.5 * math.cos(math.pi * i / a)) if i < a else math.exp(-(i - a) / (decay * SR))
        s = 0.0
        for h, gain in enumerate(harmonics):
            s += gain * math.sin(2 * math.pi * freq * (h + 1) * i / SR)
        out.append(s * env * amp)
    return out


def chime():
    """Win jingle: a warm, soft arpeggio."""
    notes = [392.0, 493.88, 587.33, 783.99]
    length = int(1.5 * SR)
    out = [0.0] * length
    for k, f in enumerate(notes):
        seg = tone(f, 1.0, attack=0.01, decay=0.42, amp=0.28)
        start = int(k * 0.14 * SR)
        for i, s in enumerate(seg):
            if start + i < length:
                out[start + i] += s
    return normalize(out, 0.5)


def main():
    os.makedirs(OUT, exist_ok=True)
    write_wav("draw.wav", card_flick(0.15, centre=2700, decay=0.045))
    write_wav("discard.wav", card_flick(0.17, centre=2100, decay=0.055))
    write_wav("deal.wav", card_flick(0.12, centre=2900, decay=0.035, amp=0.8))
    write_wav("shuffle.wav", shuffle(0.9, 16))
    write_wav("see.wav", shuffle(0.55, 9))
    write_wav("win.wav", chime())
    write_wav("tap.wav", tone(880.0, 0.12, attack=0.004, decay=0.04, amp=0.25))
    print("wrote", sorted(f for f in os.listdir(OUT) if f.endswith(".wav")))


if __name__ == "__main__":
    main()
