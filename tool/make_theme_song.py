"""Composes the app's theme song: an original, cheerful 16-bar loop.

Pure Python (no packages), so anyone can rebuild it:

    python3 tool/make_theme_song.py assets/sounds/theme.wav

It stays a WAV: AAC adds silence at the start, which would hiccup at the
loop point.

C major, 112 bpm: a bouncy lead, bass, plucked chords and light drums. The
end leads back into the start and note tails wrap around, so it loops
without a gap.
"""

import math
import random
import struct
import sys
import wave

RATE = 22050
BPM = 112
BEAT = 60 / BPM
BAR = 4 * BEAT

# Chord per half bar: (bass root, chord tones). MIDI notes, C4 = 60.
C = (48, (60, 64, 67))
G = (43, (59, 62, 67))
Am = (45, (60, 64, 69))
F = (41, (60, 65, 69))
Dm = (50, (62, 65, 69))
CHORDS = [
    # A: C G Am F | C G F-G C
    C, C, G, G, Am, Am, F, F,
    C, C, G, G, F, G, C, C,
    # B: F C Dm G | Am F G G
    F, F, C, C, Dm, Dm, G, G,
    Am, Am, F, F, G, G, G, G,
]

# Lead melody per bar: (MIDI note or None for a rest, beats).
MELODY = [
    [(72, .5), (76, .5), (79, 1), (76, .5), (79, .5), (84, 1)],
    [(83, 1), (79, .5), (74, .5), (79, 2)],
    [(76, .5), (81, .5), (84, 1), (81, .5), (79, .5), (76, 1)],
    [(77, 1), (76, .5), (74, .5), (72, 2)],
    [(72, .5), (76, .5), (79, 1), (76, .5), (79, .5), (84, 1)],
    [(86, 1), (83, .5), (79, .5), (83, 2)],
    [(81, 1), (77, 1), (79, 1), (74, 1)],
    [(72, 3), (None, 1)],
    [(77, .5), (81, .5), (84, 1), (81, 1), (77, 1)],
    [(79, .5), (76, .5), (72, 1), (76, 1), (79, 1)],
    [(77, .5), (74, .5), (77, .5), (81, .5), (79, 1), (77, 1)],
    [(76, 1), (74, 1), (71, 1), (74, 1)],
    [(72, .5), (76, .5), (81, 1), (79, .5), (76, .5), (72, 1)],
    [(77, .5), (81, .5), (84, 1), (86, 1), (84, 1)],
    [(83, 1), (79, 1), (86, 1), (83, 1)],
    [(79, 2), (74, .5), (76, .5), (77, .5), (71, .5)],
]

LENGTH = int(len(MELODY) * BAR * RATE)
TAIL = int(RATE * 1.0)
out = [0.0] * (LENGTH + TAIL)


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def add(start_s, samples):
    i0 = int(start_s * RATE)
    for i, v in enumerate(samples):
        out[i0 + i] += v


def lead(note, beats):
    """Soft square-ish tone with a little vibrato."""
    f = hz(note)
    n = int((beats * BEAT + 0.08) * RATE)
    held = beats * BEAT * 0.92
    res = []
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.012) * (0.75 + 0.25 * math.exp(-t * 6))
        if t > held:
            env *= max(0, 1 - (t - held) / 0.08)
        ph = 2 * math.pi * f * t + 0.6 * math.sin(2 * math.pi * 5.5 * t) * min(1, t / 0.25)
        res.append(0.16 * env * (math.sin(ph) + 0.28 * math.sin(3 * ph) + 0.12 * math.sin(5 * ph)))
    return res


def bass(note, beats):
    """Round triangle-like bass."""
    f = hz(note)
    n = int((beats * BEAT) * RATE)
    res = []
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.008) * math.exp(-t * 2.2) * min(1, (n - i) / (0.03 * RATE))
        ph = 2 * math.pi * f * t
        res.append(0.30 * env * (math.sin(ph) - math.sin(3 * ph) / 9 + math.sin(5 * ph) / 25))
    return res


def pluck(note):
    """Short bell-ish pluck for the chord arpeggio."""
    f = hz(note)
    n = int(0.45 * RATE)
    res = []
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.004) * math.exp(-t * 9)
        ph = 2 * math.pi * f * t
        res.append(0.07 * env * (math.sin(ph) + 0.35 * math.sin(2 * ph)))
    return res


def kick():
    n = int(0.18 * RATE)
    res, ph = [], 0.0
    for i in range(n):
        t = i / RATE
        ph += 2 * math.pi * (50 + 90 * math.exp(-t * 30)) / RATE
        res.append(0.45 * math.exp(-t * 22) * math.sin(ph))
    return res


rng = random.Random(7)


def snare():
    n = int(0.14 * RATE)
    return [
        0.12 * math.exp(-(i / RATE) * 28) * (rng.uniform(-1, 1) + 0.5 * math.sin(2 * math.pi * 185 * i / RATE))
        for i in range(n)
    ]


def hat():
    n = int(0.035 * RATE)
    prev, res = 0.0, []
    for i in range(n):
        x = rng.uniform(-1, 1)
        res.append(0.035 * math.exp(-(i / RATE) * 90) * (x - prev))  # crude high-pass: brighter
        prev = x
    return res


for b, bar in enumerate(MELODY):
    t0 = b * BAR
    # Lead.
    t = t0
    for note, beats in bar:
        if note is not None:
            add(t, lead(note, beats))
        t += beats * BEAT
    for half in range(2):
        root, tones = CHORDS[b * 2 + half]
        th = t0 + half * 2 * BEAT
        # Bass: root, then fifth.
        add(th, bass(root, 1))
        add(th + BEAT, bass(root + 7, 1))
        # Arpeggio in eighths: up and back.
        for k, note in enumerate([tones[0], tones[1], tones[2], tones[1]]):
            add(th + k * BEAT / 2, pluck(note + 12 if k == 2 else note))
    # Drums: kick on 1 and 3, snare on 2 and 4, hats on the eighths.
    for beat in range(4):
        add(t0 + beat * BEAT, kick() if beat % 2 == 0 else snare())
        for e in range(2):
            add(t0 + (beat + e / 2) * BEAT, hat())
    # A little fill into the loop point.
    if b == len(MELODY) - 1:
        add(t0 + 3.5 * BEAT, snare())
        add(t0 + 3.75 * BEAT, snare())

# Wrap the tail onto the start, so the loop is seamless.
for i in range(TAIL):
    out[i] += out[LENGTH + i]
out = out[:LENGTH]

peak = max(abs(v) for v in out)
scale = 0.89 / peak
frames = b"".join(struct.pack("<h", int(max(-1, min(1, v * scale)) * 32767)) for v in out)

path = sys.argv[1] if len(sys.argv) > 1 else "theme.wav"
with wave.open(path, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes(frames)
print(f"{path}: {LENGTH / RATE:.1f} s")
