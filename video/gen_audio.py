#!/usr/bin/env python3
"""Pure-stdlib soundbed for the String Pets launch film -> out/soundtrack.wav (29.0s).

Warm Rhodes-like chords + soft marimba, a light pulse, soft pops on the three panel
entrances (10.2 / 12.6 / 15.0s), a gentle swell into the optimization beat, and a
clean resolve at 29.0s. Sine/FM voices only (no square waves).
"""
import math
import os
import random
import struct
import wave

SR = 44100
DUR = 29.0
N = int(SR * DUR)
L = [0.0] * N
Rch = [0.0] * N
random.seed(11)
TAU = 2 * math.pi


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def add(t0, dur, fn, gain, pan=0.0):
    s0 = int(t0 * SR)
    gl, gr = gain * (1 - pan) ** 0.5 * 0.71 * 1.41, gain * (1 + pan) ** 0.5 * 0.71 * 1.41
    for i in range(int(dur * SR)):
        j = s0 + i
        if 0 <= j < N:
            v = fn(i / SR)
            L[j] += gl * v
            Rch[j] += gr * v


def rhodes(note, t0, dur, gain, pan=0.0):
    f = midi(note)

    def fn(t):
        env = min(1.0, t / 0.006) * math.exp(-1.1 * t) * min(1.0, (dur - t) / 0.25)
        mod = math.sin(TAU * f * t) * 1.2 * math.exp(-6 * t)          # soft FM bark on the attack
        trem = 1 + 0.06 * math.sin(TAU * 4.5 * t)
        return env * trem * (math.sin(TAU * f * t + mod) + 0.18 * math.sin(TAU * 2 * f * t))
    add(t0, dur, fn, gain, pan)


def marimba(note, t0, gain, pan=0.0):
    f = midi(note)

    def fn(t):
        return min(1.0, t / 0.002) * (math.exp(-7 * t) * math.sin(TAU * f * t) + 0.25 * math.exp(-22 * t) * math.sin(TAU * 3.93 * f * t))
    add(t0, 0.9, fn, gain, pan)


def pad(note, t0, dur, gain, pan=0.0, att=1.2):
    f = midi(note)

    def fn(t):
        env = min(1.0, t / att) * min(1.0, (dur - t) / 1.0)
        return env * (0.6 * math.sin(TAU * f * t) + 0.4 * math.sin(TAU * f * 1.003 * t + 0.4 * math.sin(TAU * 0.3 * t)))
    add(t0, dur, fn, gain, pan)


def thump(t0, gain):
    def fn(t):
        fr = 52 + 60 * math.exp(-30 * t)
        return math.exp(-11 * t) * math.sin(TAU * fr * t)
    add(t0, 0.35, fn, gain)


def tick(t0, gain, pan=0.0):
    state = [0.0]

    def fn(t):
        n = random.uniform(-1, 1)
        state[0] = n - state[0] * 0.6   # bright-ish, very short
        return math.exp(-70 * t) * state[0]
    add(t0, 0.06, fn, gain, pan)


def pop(t0, note, gain):
    f = midi(note)

    def fn(t):
        fr = f * (1 + 0.6 * math.exp(-40 * t))
        return min(1.0, t / 0.002) * math.exp(-14 * t) * math.sin(TAU * fr * t)
    add(t0, 0.4, fn, gain)
    marimba(note + 12, t0 + 0.01, gain * 0.45)


BPM = 96
BEAT = 60.0 / BPM
# Fmaj9 – Am7 – Dm9 – Bbmaj7(#11) ; root offsets in MIDI
PROG = [
    (41, [57, 60, 64, 67]),   # F  : A C E G
    (45, [55, 60, 64, 67]),   # Am7: G C E G
    (38, [57, 60, 64, 65]),   # Dm9: A C E F
    (46, [57, 62, 65, 69]),   # Bbmaj7
]
BAR = BEAT * 4

# --- Beat 1 + 2 (0–10): sparse Rhodes, marimba motif for the chase ---
t = 0.0
bar = 0
while t < 19.5:
    root, ch = PROG[bar % 4]
    for k, n in enumerate(ch):
        rhodes(n, t + k * 0.012, BAR, 0.055 if t < 4 else 0.065, pan=(k - 1.5) * 0.25)
    rhodes(root + 12, t, BAR, 0.05)
    t += BAR
    bar += 1

motif = [72, 76, 79, 76, 77, 76, 72, 74]
for i in range(16):
    s = 0.25 + i * BEAT / 2
    if s < 4.0:
        marimba(motif[i % 8], s, 0.11, pan=0.3 * math.sin(i))
marimba(84, 2.0, 0.12)   # the bat

# light pulse from beat 2 onward
s = 4.0
while s < 19.4:
    thump(s, 0.16)
    tick(s + BEAT / 2, 0.035, pan=0.3)
    s += BEAT
# team arrives / title lands
marimba(79, 5.2, 0.12)
marimba(84, 5.2 + BEAT / 2, 0.10)

# --- Beat 3 panel pops ---
for s, n in ((10.2, 72), (12.6, 76), (15.0, 79)):
    pop(s, n, 0.22)
# a playful arpeggio line under the panels
arp = [72, 76, 79, 84, 79, 76]
i = 0
s = 10.2
while s < 19.3:
    marimba(arp[i % len(arp)], s, 0.06, pan=-0.4 + 0.8 * ((i % 6) / 5))
    s += BEAT
    i += 1

# --- Beat 4 (19.5–24.8): calm swell, lower register ---
for n, p in ((38, 0.0), (50, -0.2), (57, 0.2), (60, -0.1), (64, 0.1), (69, 0.0)):
    pad(n, 19.3, 5.8, 0.06, pan=p, att=1.6)
for k, s in enumerate((20.45, 20.67, 20.89)):
    marimba((74, 77, 81)[k], s, 0.08)
s = 21.0
while s < 24.6:
    thump(s, 0.08)
    s += BEAT * 2

# --- Beat 5 (24.8–29.0): resolve on F major ---
for k, n in enumerate((53, 57, 60, 64, 67, 72)):
    rhodes(n, 25.0 + k * 0.03, 4.0, 0.06, pan=(k - 2.5) * 0.15)
rhodes(29, 25.0, 4.0, 0.08)
pad(41, 24.9, 4.1, 0.05)
marimba(84, 25.5, 0.09)
marimba(88, 25.5 + BEAT / 2, 0.07)
marimba(91, 25.5 + BEAT, 0.06)

# --- master: gentle low-pass, fades, normalise ---
out_l = [0.0] * N
out_r = [0.0] * N
yl = yr = 0.0
a = 0.42
for i in range(N):
    yl += a * (L[i] - yl)
    yr += a * (Rch[i] - yr)
    tt = i / SR
    g = min(1.0, tt / 0.25)
    if tt > 27.6:
        g *= max(0.0, (DUR - tt) / 1.4) ** 1.5
    out_l[i] = yl * g
    out_r[i] = yr * g
peak = max(max(abs(v) for v in out_l), max(abs(v) for v in out_r)) or 1.0
scale = 0.85 / peak
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(os.path.join(here, "out"), exist_ok=True)
path = os.path.join(here, "out", "soundtrack.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    frames = bytearray()
    for vl, vr in zip(out_l, out_r):
        frames += struct.pack("<hh", int(max(-1.0, min(1.0, vl * scale)) * 32767), int(max(-1.0, min(1.0, vr * scale)) * 32767))
    w.writeframes(bytes(frames))
print(f"wrote {path} ({N / SR:.2f}s, peak scaled {scale:.3f})")
