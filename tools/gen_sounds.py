#!/usr/bin/env python3
"""Synthesises the game's sound effects (no external assets needed).

The card sounds are soft, papery flicks: band-passed noise with a smooth
attack and exponential decay, layered with a quieter low-frequency body.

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


def bandpass(samples, center, q=0.9):
    """Chamberlin state-variable band-pass."""
    f = 2.0 * math.sin(math.pi * center / SR)
    qq = 1.0 / q
    low = band = 0.0
    out = []
    for s in samples:
        high = s - low - qq * band
        band += f * high
        low += f * band
        out.append(band)
    return out


def normalize(samples, peak=0.6):
    m = max(1e-9, max(abs(s) for s in samples))
    return [s * peak / m for s in samples]


def mix(*tracks):
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for t in tracks:
        for i, s in enumerate(t):
            out[i] += s
    return out


def soft_clip(samples):
    return [math.tanh(1.4 * s) / math.tanh(1.4) for s in samples]


def card_flick(duration=0.16, center=2400.0, amp=1.0, decay=0.05):
    """One card: a bright paper tick over a soft body."""
    n = int(duration * SR)
    noise = [random.uniform(-1, 1) for _ in range(n)]
    body = bandpass(noise, center * 0.62, 0.7)
    tick = bandpass(noise, center * 1.45, 1.1)
    env_body = smooth_env(n, 0.004, decay)
    env_tick = smooth_env(n, 0.001, decay * 0.35)
    out = [(body[i] * env_body[i] * 1.0 + tick[i] * env_tick[i] * 0.45) * amp
           for i in range(n)]
    return normalize(soft_clip(out), 0.55 * amp)


def shuffle(duration=0.85, flicks=14):
    """Several overlapping soft flicks, like a gentle riffle."""
    n = int(duration * SR)
    out = [0.0] * n
    for _ in range(flicks):
        t = random.uniform(0.0, duration - 0.18)
        flick = card_flick(0.16, center=random.uniform(1900, 3200), amp=random.uniform(0.35, 0.7))
        start = int(t * SR)
        for i, s in enumerate(flick):
            if start + i < n:
                out[start + i] += s
    return normalize(out, 0.5)


def tone(freq, duration, attack=0.01, decay=0.35, amp=0.5, harmonics=(1.0, 0.25, 0.1)):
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
    """Win jingle: a soft ascending arpeggio."""
    notes = [523.25, 659.25, 783.99, 1046.5]
    length = int(1.4 * SR)
    out = [0.0] * length
    for k, f in enumerate(notes):
        seg = tone(f, 0.9, attack=0.008, decay=0.3, amp=0.32)
        start = int(k * 0.13 * SR)
        for i, s in enumerate(seg):
            if start + i < length:
                out[start + i] += s
    return normalize(out, 0.55)


def main():
    os.makedirs(OUT, exist_ok=True)
    write_wav("draw.wav", card_flick(0.15, center=2600, decay=0.045))
    write_wav("discard.wav", card_flick(0.17, center=2000, decay=0.055))
    write_wav("deal.wav", card_flick(0.12, center=2800, decay=0.035, amp=0.8))
    write_wav("shuffle.wav", shuffle(0.85, 14))
    write_wav("see.wav", shuffle(0.5, 8))
    write_wav("win.wav", chime())
    write_wav("tap.wav", tone(880.0, 0.12, attack=0.004, decay=0.04, amp=0.3))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
