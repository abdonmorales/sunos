#!/usr/bin/env python3
# Generates the SunOS startup chime, an original sound: an F major add9 chord
# with bell-like partials, 3.2 seconds, 48 kHz stereo WAV. Standard library only,
# so settings/script.sunos can run it inside the image at build time.
# Usage: python3 make-startup-chime.py OUTPUT.wav
import math, struct, sys, wave

RATE = 48000
DURATION = 3.2
NOTES = [174.61, 261.63, 349.23, 440.00, 523.25, 783.99]  # F3 C4 F4 A4 C5 G5
PARTIALS = [(1, 1.0), (2, 0.35), (3, 0.12), (4.2, 0.05)]  # bell-like overtones

n = int(RATE * DURATION)
left = [0.0] * n
right = [0.0] * n
for i, freq in enumerate(NOTES):
    decay = 1.1 - 0.08 * i  # higher notes fade sooner
    pan = 0.5 + 0.35 * ((i % 2) * 2 - 1) * (i / len(NOTES))
    steps = [2 * math.pi * freq * mult / RATE for mult, _ in PARTIALS]
    for k in range(n):
        t = k / RATE
        env = (1 - math.exp(-t / 0.012)) * math.exp(-t / decay)
        s = 0.0
        for (mult, amp), step in zip(PARTIALS, steps):
            s += amp * math.sin(step * k)
        s *= env
        left[k] += s * (1 - pan)
        right[k] += s * pan

fade_samples = int(0.3 * RATE)
for k in range(n - fade_samples, n):
    f = (n - k) / fade_samples
    left[k] *= f
    right[k] *= f

peak = max(max(abs(x) for x in left), max(abs(x) for x in right))
gain = 10 ** (-3 / 20) / peak  # normalize to -3 dBFS
frames = bytearray()
for l, r in zip(left, right):
    frames += struct.pack('<hh', int(l * gain * 32767), int(r * gain * 32767))

with wave.open(sys.argv[1], 'wb') as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes(bytes(frames))
