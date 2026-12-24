#!/usr/bin/env python3
"""Synthesises the game's sound effects (no external assets needed).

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
        data = b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767 * 0.5)) for s in samples)
        w.writeframes(data)


def envelope(n, attack=0.002, decay=0.09):
    a = int(attack * SR)
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        else:
            out.append(math.exp(-(i - a) / (decay * SR)))
    return out


def lowpass(samples, alpha):
    out, prev = [], 0.0
    for s in samples:
        prev = prev + alpha * (s - prev)
        out.append(prev)
    return out


def card_flick(duration=0.12, tone=2600.0, brightness=0.5):
    """A short paper flick: filtered noise plus a tiny tonal tick."""
    n = int(duration * SR)
    env = envelope(n, 0.001, 0.045)
    noise = [random.uniform(-1, 1) for _ in range(n)]
    noise = lowpass(noise, brightness)
    out = []
    for i in range(n):
        tick = math.sin(2 * math.pi * tone * i / SR) * math.exp(-i / (0.012 * SR))
        out.append((noise[i] * 0.8 + tick * 0.25) * env[i])
    return out


def shuffle(duration=0.9):
    """Several overlapping flicks, like a riffle shuffle."""
    n = int(duration * SR)
    out = [0.0] * n
    t = 0.0
    while t < duration - 0.1:
        flick = card_flick(0.1, tone=random.uniform(1800, 3200), brightness=random.uniform(0.35, 0.6))
        start = int(t * SR)
        for i, s in enumerate(flick):
            if start + i < n:
                out[start + i] += s * random.uniform(0.5, 1.0)
        t += random.uniform(0.03, 0.09)
    return out


def tone(freq, duration, decay=0.35, amp=0.5):
    n = int(duration * SR)
    return [math.sin(2 * math.pi * freq * i / SR) * math.exp(-i / (decay * SR)) * amp for i in range(n)]


def chime():
    """Win jingle: a small ascending arpeggio."""
    notes = [523.25, 659.25, 783.99, 1046.5]
    out = []
    for k, f in enumerate(notes):
        seg = tone(f, 0.6, decay=0.25, amp=0.4)
        if k == 0:
            out = seg
        else:
            for i, s in enumerate(seg):
                idx = int(k * 0.13 * SR) + i
                if idx < len(out):
                    out[idx] += s
                else:
                    out.append(s)
    return out


def deal_tick():
    return card_flick(0.09, tone=3000.0, brightness=0.55)


def main():
    os.makedirs(OUT, exist_ok=True)
    write_wav("draw.wav", card_flick(0.11, tone=2400.0, brightness=0.5))
    write_wav("discard.wav", card_flick(0.13, tone=1900.0, brightness=0.4))
    write_wav("deal.wav", deal_tick())
    write_wav("shuffle.wav", shuffle())
    write_wav("see.wav", shuffle(0.5))
    write_wav("win.wav", chime())
    write_wav("tap.wav", tone(880.0, 0.08, decay=0.03, amp=0.3))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
