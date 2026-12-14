#!/usr/bin/env python3
"""Pure-stdlib soundtrack synth for the String Pets launch video -> out/soundtrack.wav (43.0s)."""
import math
import os
import random
import struct
import wave

SR = 32000
DUR = 43.0
N = int(SR * DUR)
L = [0.0] * N
random.seed(7)
BPM = 96
BEAT = 60.0 / BPM
BAR = BEAT * 4


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def add(t0, dur, fn, gain):
    s0 = int(t0 * SR)
    n = int(dur * SR)
    for i in range(n):
        j = s0 + i
        if 0 <= j < N:
            L[j] += gain * fn(i / SR)


def tri(ph):
    x = ph % 1.0
    return 4 * x - 1 if x < 0.5 else 3 - 4 * x


def pad(freq, t0, dur, gain):
    def fn(t):
        env = min(1.0, t / 0.5) * min(1.0, (dur - t) / 0.6)
        return env * (0.7 * math.sin(2 * math.pi * freq * t) + 0.3 * tri(freq * 1.002 * t))
    add(t0, dur, fn, gain)


def pluck(freq, t0, gain, dec=5.0):
    def fn(t):
        return math.exp(-dec * t) * min(1.0, t / 0.004) * (0.8 * tri(freq * t) + 0.2 * math.sin(4 * math.pi * freq * t))
    add(t0, 0.8, fn, gain)


def bass(freq, t0, dur, gain):
    def fn(t):
        env = min(1.0, t / 0.01) * math.exp(-1.6 * t) * min(1.0, (dur - t) / 0.05)
        return env * (math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t))
    add(t0, dur, fn, gain)


def kick(t0, gain):
    def fn(t):
        f = 45 + 90 * math.exp(-28 * t)
        return math.exp(-9 * t) * math.sin(2 * math.pi * f * t)
    add(t0, 0.35, fn, gain)


def noise_hit(t0, dur, gain, dec, lp=0.25):
    state = [0.0]

    def fn(t):
        state[0] += lp * (random.uniform(-1, 1) - state[0])
        return math.exp(-dec * t) * state[0]
    add(t0, dur, fn, gain)


def boing(t0, gain=0.35):
    def fn(t):
        f = 220 + 260 * (1 - math.exp(-10 * t)) + 30 * math.sin(2 * math.pi * 14 * t)
        return math.exp(-5 * t) * math.sin(2 * math.pi * f * t)
    add(t0, 0.6, fn, gain)


def pop(t0, gain=0.35):
    def fn(t):
        f = 600 + 900 * math.exp(-40 * t)
        return math.exp(-28 * t) * math.sin(2 * math.pi * f * t)
    add(t0, 0.2, fn, gain)


def chime(t0, root=84, gain=0.22):
    for k, iv in enumerate((0, 7, 12)):
        f = midi(root + iv)
        add(t0 + k * 0.05, 1.6, lambda t, f=f: math.exp(-3 * t) * (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(2 * math.pi * 2.01 * f * t)), gain)


def swish(t0, gain=0.12):
    noise_hit(t0, 0.22, gain, 14, 0.5)
    pluck(midi(79), t0, gain * 0.9, 12)


# --- music: Cmaj7 - Am7 - Fmaj7 - G6, warm & soft ---
CHORDS = [(48, [60, 64, 67, 71]), (45, [57, 60, 64, 67]), (41, [57, 60, 65, 69]), (43, [59, 62, 67, 64])]
bars = int(math.ceil(DUR / BAR))
for b in range(bars):
    t = b * BAR
    root, notes = CHORDS[b % 4]
    for n in notes:
        pad(midi(n), t, BAR + 0.3, 0.035)
    bass(midi(root), t, BEAT * 1.5, 0.22)
    bass(midi(root), t + BEAT * 2, BEAT * 1.5, 0.18)
    bass(midi(root + 7), t + BEAT * 3.5, BEAT * 0.5, 0.12)
    if t > 1.5:  # groove enters after the intro roll
        for k in range(4):
            if k in (0, 2):
                kick(t + k * BEAT, 0.42)
            else:
                noise_hit(t + k * BEAT, 0.25, 0.10, 18, 0.35)
            noise_hit(t + k * BEAT + BEAT / 2, 0.06, 0.035, 60, 0.9)
    arp = notes + [notes[1] + 12]
    for k in range(8):
        if (b + k) % 3 != 2:
            pluck(midi(arp[(k * 2 + b) % len(arp)] + 12), t + k * BEAT / 2, 0.05)

# --- synced SFX ---
for s in (1.0, 2.55, 8.8, 9.5, 9.85):
    boing(s, 0.30 if s < 9 else 0.18)
for s in (11.5, 14.2, 15.25):
    pop(s, 0.35)
pop(13.05, 0.22)  # soft landing
for s in (5.5, 16.5, 17.5, 19.8, 22.3, 24.8, 27.3, 29.8, 32.3, 34.0, 40.0):
    swish(s)
for s, r in ((35.35, 84), (36.55, 86), (37.75, 88)):
    chime(s, r)
chime(40.2, 79, 0.18)

# --- master: gentle 1-pole low-pass, fade in/out, normalise ---
out = [0.0] * N
y = 0.0
a = 0.55
for i in range(N):
    y += a * (L[i] - y)
    t = i / SR
    g = min(1.0, t / 0.4)
    if t > 42.5:
        g *= max(0.0, (43.0 - t) / 0.5)
    out[i] = y * g
peak = max(abs(v) for v in out) or 1.0
scale = 0.85 / peak
os.makedirs(os.path.join(os.path.dirname(os.path.abspath(__file__)), "out"), exist_ok=True)
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "soundtrack.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    frames = bytearray()
    for v in out:
        s = int(max(-1.0, min(1.0, v * scale)) * 32767)
        frames += struct.pack("<hh", s, s)
    w.writeframes(bytes(frames))
print(f"wrote {path} ({N / SR:.2f}s, peak scaled {scale:.3f})")
