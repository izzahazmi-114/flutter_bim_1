"""Create three original, seamless background loops for Bimo's song shop.

Run: python3 tool/make_shop_songs.py
Only the Python standard library is needed.
"""

from array import array
from pathlib import Path
import math
import random
import wave

RATE = 22050
DEST = Path(__file__).resolve().parents[1] / "assets" / "sounds"


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def tone(out, start, beats, bpm, note, volume, voice="bell", release=0.12):
    duration = beats * 60 / bpm
    total = int((duration + release) * RATE)
    start_sample = int(start * RATE)
    frequency = hz(note)
    length = len(out)
    for i in range(total):
        t = i / RATE
        if t < duration:
            envelope = min(1.0, t / 0.012) * (0.72 + 0.28 * math.exp(-t * 5))
        else:
            envelope = max(0.0, 1 - (t - duration) / release) * 0.62
        phase = 2 * math.pi * frequency * t
        if voice == "arcade":
            sound = math.sin(phase) + 0.32 * math.sin(3 * phase) + 0.12 * math.sin(5 * phase)
        elif voice == "soft":
            sound = math.sin(phase) + 0.13 * math.sin(2 * phase)
        elif voice == "bass":
            sound = math.sin(phase) - 0.14 * math.sin(3 * phase)
        else:
            sound = math.sin(phase) + 0.25 * math.sin(2 * phase)
        out[(start_sample + i) % length] += volume * envelope * sound


def drum(out, start, kind, rng):
    duration = 0.16 if kind == "kick" else 0.09
    start_sample = int(start * RATE)
    phase = 0.0
    for i in range(int(duration * RATE)):
        t = i / RATE
        if kind == "kick":
            phase += 2 * math.pi * (55 + 75 * math.exp(-t * 30)) / RATE
            sound = 0.25 * math.exp(-t * 23) * math.sin(phase)
        else:
            sound = 0.07 * math.exp(-t * 37) * rng.uniform(-1, 1)
        out[(start_sample + i) % len(out)] += sound


SONGS = {
    "sunny": {
        "bpm": 122,
        "voice": "bell",
        "chords": [(48, 60, 64, 67), (43, 59, 62, 67), (45, 60, 64, 69), (41, 60, 65, 69)] * 2,
        "melody": [
            [(72, .5), (76, .5), (79, 1), (81, 1), (79, 1)],
            [(74, 1), (79, .5), (83, .5), (79, 1), (74, 1)],
            [(76, .5), (81, .5), (84, 1), (81, 1), (79, 1)],
            [(77, 1), (76, 1), (72, 1), (69, 1)],
            [(72, .5), (76, .5), (79, .5), (84, .5), (81, 1), (79, 1)],
            [(74, .5), (79, .5), (83, 1), (86, 1), (83, 1)],
            [(81, 1), (76, 1), (79, 1), (76, 1)],
            [(77, 1), (76, .5), (72, .5), (69, 1), (72, 1)],
        ],
        "drums": True,
    },
    "calm": {
        "bpm": 88,
        "voice": "soft",
        "chords": [(45, 60, 64, 69), (41, 60, 65, 69), (48, 60, 64, 67), (43, 59, 62, 67)] * 2,
        "melody": [
            [(76, 1), (72, 1), (69, 2)],
            [(72, 1), (77, 1), (76, 2)],
            [(79, 1), (76, 1), (72, 2)],
            [(74, 1), (71, 1), (67, 2)],
            [(72, 1), (76, 1), (81, 2)],
            [(77, 1), (76, 1), (72, 2)],
            [(79, 1), (84, 1), (76, 2)],
            [(74, 1), (71, 1), (69, 1), (72, 1)],
        ],
        "drums": False,
    },
    "arcade": {
        "bpm": 132,
        "voice": "arcade",
        "chords": [(48, 60, 64, 67), (50, 62, 65, 69), (43, 59, 62, 67), (48, 60, 64, 67)] * 2,
        "melody": [
            [(72, .5), (79, .5), (84, .5), (79, .5), (76, 1), (79, 1)],
            [(74, .5), (81, .5), (86, .5), (81, .5), (77, 1), (81, 1)],
            [(71, .5), (74, .5), (79, 1), (86, .5), (83, .5), (79, 1)],
            [(72, 1), (84, .5), (79, .5), (76, 1), (72, 1)],
            [(76, .5), (79, .5), (84, 1), (88, 1), (84, 1)],
            [(77, .5), (81, .5), (86, 1), (89, 1), (86, 1)],
            [(83, .5), (79, .5), (74, 1), (79, .5), (83, .5), (86, 1)],
            [(84, 1), (79, .5), (76, .5), (72, 1), (79, 1)],
        ],
        "drums": True,
    },
}


def render(name, song):
    bpm = song["bpm"]
    beat = 60 / bpm
    bar_seconds = 4 * beat
    out = array("f", [0]) * int(8 * bar_seconds * RATE)
    rng = random.Random(23)
    for bar, chord in enumerate(song["chords"]):
        start = bar * bar_seconds
        root, *notes = chord
        for beat_index in range(4):
            t = start + beat_index * beat
            if beat_index in (0, 2):
                tone(out, t, .8, bpm, root, .18 if name != "calm" else .11, "bass")
            tone(out, t, .45, bpm, notes[beat_index % 3] + 12,
                 .055 if name != "calm" else .065, "soft")
            if song["drums"]:
                drum(out, t, "kick" if beat_index % 2 == 0 else "hat", rng)
                drum(out, t + beat / 2, "hat", rng)
        elapsed = 0.0
        for note, note_beats in song["melody"][bar]:
            tone(out, start + elapsed * beat, note_beats * .9, bpm, note,
                 .14 if name != "calm" else .12, song["voice"])
            elapsed += note_beats
    peak = max(abs(v) for v in out) or 1
    path = DEST / f"song_{name}.wav"
    with wave.open(str(path), "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(RATE)
        audio.writeframes(array("h", (int(v / peak * 27000) for v in out)).tobytes())
    print(f"{path.name}: {len(out) / RATE:.1f}s")


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    for song_name, song_spec in SONGS.items():
        render(song_name, song_spec)
