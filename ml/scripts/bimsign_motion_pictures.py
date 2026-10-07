"""Export one animated "picture" per BIM-SIGN word for the app.

For each word, picks the most typical clip in the dataset's train split (the
medoid in the model's feature space, so an unusual signer isn't chosen) and
saves its upper body and hands, smoothed and trimmed, to
assets/signs/motion/<word>.json. The app draws it as a moving figure
(lib/widgets/sign_motion_view.dart) for words without a photo.

Dataset: BIM-SIGN Pose (Japar & Abdul Raki, Zenodo 2026, CC BY-NC 4.0),
https://zenodo.org/records/21631884 — see train_motion.py for setup.

    ml/.venv/bin/python ml/scripts/bimsign_motion_pictures.py
"""
import json
from pathlib import Path

import numpy as np
import pandas as pd

from train_motion import DATA, DATASET_ASPECT, clip_features, word_label

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "signs" / "motion"

# Pose landmarks kept for the figure (MediaPipe numbering).
BODY = [0, 2, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]  # nose, eyes, ears, mouth, shoulders, elbows, wrists
L_SHOULDER, R_SHOULDER = 11, 12
# Every frame of the 30 fps recording: halving to 15 fps made the figure miss
# quick finger changes and land on frames where a hand was lost
# (ml/scripts/check_motion_fidelity.py measures this).
STEP = 1
# Longest clip usable() accepts, so no sign is squeezed into fewer frames
# (that made long signs play faster than they were signed).
MAX_FRAMES = 160
CANDIDATES = 60     # clips per word compared to find the most typical one


def file_name(label):
    return label.lower().replace(" ", "_") + ".json"


def load(gloss, sample_id):
    a = np.load(DATA / "keypoints_258" / gloss / f"{sample_id}.npy").astype(np.float32)
    pose = a[:, :132].reshape(-1, 33, 4)
    hands = np.stack([a[:, 132:195].reshape(-1, 21, 3), a[:, 195:258].reshape(-1, 21, 3)], axis=1)
    return pose, hands


def usable(pose, hands):
    """Both shoulders clearly visible, a hand in most frames, sensible length."""
    present = np.abs(hands).reshape(len(hands), 2, -1).sum(-1) > 0
    shoulders = pose[:, [L_SHOULDER, R_SHOULDER], 3].min(1) > 0.6
    return 25 <= len(hands) <= 160 and present.any(1).mean() > 0.6 and shoulders.mean() > 0.8


def fill_gaps(track, present, max_gap=4):
    """Linear interpolation over short gaps where a hand was briefly lost."""
    track, present = track.copy(), present.copy()
    idx = np.flatnonzero(present)
    for a, b in zip(idx[:-1], idx[1:]):
        if 1 < b - a <= max_gap + 1:
            for t in range(a + 1, b):
                w = (t - a) / (b - a)
                track[t] = track[a] * (1 - w) + track[b] * w
                present[t] = True
    return track, present


def smooth(track, present):
    """3-frame moving average over consecutive present frames."""
    out = track.copy()
    for t in range(1, len(track) - 1):
        if present[t - 1] and present[t] and present[t + 1]:
            out[t] = (track[t - 1] + track[t] + track[t + 1]) / 3
    return out


def export(pose, hands):
    present = np.abs(hands).reshape(len(hands), 2, -1).sum(-1) > 0
    any_hand = present.any(1)
    first = max(0, np.argmax(any_hand) - 4)
    last = min(len(any_hand), len(any_hand) - np.argmax(any_hand[::-1]) + 4)
    pose, hands, present = pose[first:last], hands[first:last], present[first:last]

    # Same units on both axes, centred between the shoulders, shoulder width = 1.
    body = pose[:, BODY, :2].copy()
    body[..., 0] *= DATASET_ASPECT
    hxy = hands[..., :2].copy()
    hxy[..., 0] *= DATASET_ASPECT
    ls, rs = body[:, BODY.index(L_SHOULDER)], body[:, BODY.index(R_SHOULDER)]
    centre = np.median((ls + rs) / 2, axis=0)
    width = np.median(np.linalg.norm(ls - rs, axis=1))
    body = (body - centre) / width
    hxy = (hxy - centre) / width

    for h in (0, 1):
        hxy[:, h], present[:, h] = fill_gaps(hxy[:, h], present[:, h])
        hxy[:, h] = smooth(hxy[:, h], present[:, h])
    body = smooth(body, np.ones(len(body), bool))

    keep = np.arange(0, len(body), STEP)
    if len(keep) > MAX_FRAMES:
        keep = np.round(np.linspace(0, len(body) - 1, MAX_FRAMES)).astype(int)

    def ints(a):
        return [int(round(v * 100)) for v in a.reshape(-1)]

    return {
        "fps": 30 // STEP,
        # Per frame: 13 body points as x, y (x right, y down, shoulder width = 100).
        "body": [ints(body[t]) for t in keep],
        # Per frame: 21 hand points as x, y, or null when that hand isn't visible.
        # "left"/"right" are the dataset's hand tracks as seen in the video.
        "left": [ints(hxy[t, 0]) if present[t, 0] else None for t in keep],
        "right": [ints(hxy[t, 1]) if present[t, 1] else None for t in keep],
    }


def main():
    split = pd.read_csv(DATA / "metadata" / "splits" / "train.txt", sep="\t", header=None, names=["id", "gloss", "gid"])
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(42)
    done = {}
    for gloss in sorted(split.gloss.unique()):
        label = word_label(gloss)
        # Variants (baik_2) are other ways to sign the same word: use the main one.
        if label in done or gloss.split("_")[-1].isdigit():
            continue
        ids = split[split.gloss == gloss].id.tolist()
        rng.shuffle(ids)
        clips = []
        for i in ids:
            if not (DATA / "keypoints_258" / gloss / f"{i}.npy").exists():
                continue  # a few clips have no pose file (see the manifest)
            pose, hands = load(gloss, i)
            if usable(pose, hands):
                clips.append((i, pose, hands, clip_features(hands, DATASET_ASPECT).reshape(-1)))
            if len(clips) >= CANDIDATES:
                break
        if not clips:
            print(f"!! {label}: no usable clip")
            continue
        feats = np.stack([c[3] for c in clips])
        dist = np.linalg.norm(feats[:, None] - feats[None], axis=-1).sum(1)
        best = clips[int(np.argmin(dist))]
        data = export(best[1], best[2])
        data["source"] = best[0]
        (OUT / file_name(label)).write_text(json.dumps(data, separators=(",", ":")))
        done[label] = (best[0], len(data["body"]))
    sizes = [f.stat().st_size for f in OUT.glob("*.json")]
    print(f"{len(done)} words -> {OUT.relative_to(ROOT)} ({sum(sizes) / 1e6:.2f} MB, max {max(sizes) / 1e3:.0f} KB)")


if __name__ == "__main__":
    main()
