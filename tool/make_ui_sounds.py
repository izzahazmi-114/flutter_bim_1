"""Makes the app's tap sounds: a soft "pop" for cards and big buttons, and a
light "tick" for small things (keys, chips, icon buttons).

Pure Python (no packages):

    python3 tool/make_ui_sounds.py assets/sounds
"""

import math
import struct
import sys
import wave

RATE = 44100


def write(path, samples, peak=0.5):
    top = max(abs(v) for v in samples)
    frames = b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)
    print(f"{path}: {len(samples) / RATE * 1000:.0f} ms")


def pop():
    """A rounded bubble pop: pitch drops quickly, gentle tail."""
    n = int(0.09 * RATE)
    res, ph = [], 0.0
    for i in range(n):
        t = i / RATE
        f = 420 + 480 * math.exp(-t * 55)
        ph += 2 * math.pi * f / RATE
        env = min(1, t / 0.002) * math.exp(-t * 38)
        res.append(env * (math.sin(ph) + 0.18 * math.sin(2 * ph)))
    return res


def tick():
    """A short, bright wooden tick."""
    n = int(0.035 * RATE)
    res = []
    for i in range(n):
        t = i / RATE
        env = min(1, t / 0.001) * math.exp(-t * 160)
        res.append(env * (math.sin(2 * math.pi * 1750 * t) + 0.4 * math.sin(2 * math.pi * 3100 * t)))
    return res


out = sys.argv[1] if len(sys.argv) > 1 else "."
write(f"{out}/tap.wav", pop(), peak=0.55)
write(f"{out}/tick.wav", tick(), peak=0.4)
